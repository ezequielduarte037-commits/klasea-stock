// Devoluciones del pañol: qué puede volver y cuánto.
//
// Dos caminos, que antes se mezclaban en uno solo:
//   · SANO (sobró, no se usó, no era lo pedido): vuelve al stock en el acto.
//     No hay nada que decidir ni que reclamar.
//   · FALLADO (vino defectuoso, se rompió): queda apartado, la obra lo sigue
//     necesitando y Compras decide si se repara o se repone.
//
// Lo de acá no toca React ni Supabase: se prueba con node --test.
import { rowIsAnulado, rowMovementAt, rowSource } from "../panolMovimientos.js";
import { rowEgresoKind, rowEgresoQuantity, rowInHistory } from "../stockGrupos.js";

const EPS = 0.0005;

export function fmtCant(n) {
  const v = Number(n || 0);
  return Number.isInteger(v) ? String(v) : v.toLocaleString("es-AR", { maximumFractionDigits: 3 });
}

/** "2 u" se entiende; "2 unidad" no. Metros y kilos sí se dicen. */
export function unidadCorta(u) {
  const t = String(u || "").trim().toLowerCase();
  return ["", "u", "un", "unid", "unidad", "unidades"].includes(t) ? "u" : u;
}

// Salidas físicas hacia una persona u obra. Asignar, liberar o instalar no
// sacan nada del pañol: no hay nada que pueda "volver".
const TIPOS_SALIDA = new Set(["egreso", "egreso_obra", "reasignacion_egreso"]);

function num(value) {
  const n = Number(String(value ?? "").replace(",", "."));
  return Number.isFinite(n) ? n : 0;
}

/** La misma regla que panol_devolver_al_stock en la base. */
export function esSalidaDevolvible(row = {}) {
  if (!row?.id || rowIsAnulado(row)) return false;
  if (!rowInHistory(row)) return false;
  if (!TIPOS_SALIDA.has(rowEgresoKind(row))) return false;
  const estado = String(row.estado || "").trim().toLowerCase();
  return estado === "egresado" || rowSource(row).startsWith("egreso");
}

/** Cuánto ya volvió de cada salida, sumando devoluciones de los dos caminos. */
export function devueltoPorSalida(devoluciones = []) {
  const mapa = new Map();
  for (const dev of devoluciones) {
    if (!dev?.snapshot_id) continue;
    mapa.set(dev.snapshot_id, (mapa.get(dev.snapshot_id) || 0) + num(dev.cantidad));
  }
  return mapa;
}

export function cantidadDevolvible(row, yaVolvio = 0) {
  const salio = rowEgresoQuantity(row);
  return { salio, yaVolvio, disponible: Math.max(0, Math.round((salio - yaVolvio) * 1000) / 1000) };
}

/** Obra (o destino) a la que fue una salida, para mostrar "para 52-25". */
export function destinoDeSalida(row = {}, obraById = new Map()) {
  const id = row.egreso_destino_obra_id || row.obra_id || null;
  const obra = id ? obraById.get(id) : null;
  return obra?.codigo || row.obra?.codigo || row.sector_destino || "";
}

function normalizar(texto) {
  return String(texto || "")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .trim();
}

/**
 * Salidas que todavía pueden volver, de la más nueva a la más vieja.
 * Sin texto: las de los últimos `dias`. Con texto: todas las que coinciden
 * (producto, código, obra, quién lo retiró), porque lo que vuelve puede haber
 * salido hace un mes.
 */
export function salidasParaDevolver(rows = [], {
  devoluciones = [], obraById = new Map(), texto = "", dias = 15, ahora = Date.now(), limite = 60,
} = {}) {
  const ya = devueltoPorSalida(devoluciones);
  const buscado = normalizar(texto);
  const palabras = buscado ? buscado.split(/\s+/).filter(Boolean) : [];
  const desde = ahora - dias * 86400000;
  const lista = [];
  for (const row of rows) {
    if (!esSalidaDevolvible(row)) continue;
    const cuenta = cantidadDevolvible(row, ya.get(row.id) || 0);
    if (cuenta.disponible <= EPS) continue;
    const fecha = rowMovementAt(row);
    const destino = destinoDeSalida(row, obraById);
    if (palabras.length) {
      const pajar = normalizar([row.descripcion, row.codigo, row.variante, destino, row.retirado_por, row.egreso_nota].filter(Boolean).join(" "));
      if (!palabras.every((p) => pajar.includes(p))) continue;
    } else if (!fecha || new Date(fecha).getTime() < desde) {
      continue;
    }
    lista.push({ row, fecha, destino, ...cuenta });
  }
  lista.sort((a, b) => new Date(b.fecha || 0) - new Date(a.fecha || 0));
  return { total: lista.length, salidas: lista.slice(0, limite) };
}

// ── Seguimiento ─────────────────────────────────────────────────────────────

export const ESTADOS_ABIERTOS = ["devuelto", "en_reparacion", "esperando_reposicion"];
export const ESTADOS_AL_STOCK = new Set(["a_stock"]);

export function esAbierta(dev = {}) {
  return ESTADOS_ABIERTOS.includes(dev.estado);
}

/** Lo que volvió sano al stock: las de este camino y las reparadas/repuestas que entraron. */
export function volvioAlStock(dev = {}) {
  return dev.estado === "a_stock" || (!!dev.stock_snapshot_id && !esAbierta(dev));
}

/** Separa abiertas por estado y lo que volvió al stock en los últimos `dias`. */
export function ordenarSeguimiento(devoluciones = [], { dias = 30, ahora = Date.now() } = {}) {
  const abiertas = new Map(ESTADOS_ABIERTOS.map((estado) => [estado, []]));
  const alStock = [];
  const desde = ahora - dias * 86400000;
  for (const dev of devoluciones) {
    if (esAbierta(dev)) {
      abiertas.get(dev.estado).push(dev);
    } else if (volvioAlStock(dev)) {
      const cuando = new Date(dev.cerrado_at || dev.devuelto_at || 0).getTime();
      if (cuando >= desde) alStock.push(dev);
    }
  }
  for (const lista of abiertas.values()) {
    lista.sort((a, b) => new Date(a.devuelto_at || 0) - new Date(b.devuelto_at || 0));
  }
  alStock.sort((a, b) => new Date(b.cerrado_at || b.devuelto_at || 0) - new Date(a.cerrado_at || a.devuelto_at || 0));
  return { abiertas, alStock, totalAbiertas: [...abiertas.values()].reduce((s, l) => s + l.length, 0) };
}

/**
 * Las abiertas que por lo escrito parecen sobrantes y no fallas: se cargaron
 * por el camino viejo, que no distinguía. Sólo es una pista para ofrecer
 * "pasarla al stock"; la decisión es de quien mira el material.
 */
export function pareceSobrante(dev = {}) {
  if (!esAbierta(dev)) return false;
  if (dev.motivo === "sobrante" || dev.motivo === "no_corresponde") return true;
  const texto = normalizar(dev.detalle);
  return /(asignad\w* de mas|de mas|sobr|no se us|no lo us|no lleva|no la lleva|no lo lleva|no eran?|no necesit|no correspond)/.test(texto);
}
