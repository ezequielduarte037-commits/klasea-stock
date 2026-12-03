/*
 * Pizarra de Compras: lo mismo que Fechas de Obras, pero con proveedores y
 * rubros (03/12/2026).
 *
 *   pedir antes = desmolde del barco + semana de la columna en esa línea
 *
 * Cada barco es una fila y cada proveedor o rubro una columna. La semana se
 * cuenta desde el desmolde (−4 = un mes antes) y se carga por columna: para
 * todas las líneas (`*`) o para una en particular, que manda. Compras marca el
 * casillero (cotizando, pedido, recibido, no va); sin marca, el casillero está
 * pendiente y se pinta según cuánto falta. Lo vencido no se guarda: se calcula
 * y queda en rojo hasta que alguien lo resuelva.
 */

import { normalizarTexto } from "../calendario/calendario.js";

const MS_DIA = 86400000;

// Un barco desmoldado hace rato con un casillero vencido hace más que esto
// probablemente ya tiene lo suyo (se compró sin pasar por acá): se marca para
// confirmar en vez de en rojo. Lo mismo que el calendario (3 de entrega + 4 de gracia).
export const SEMANAS_A_CONFIRMAR = 7;
export const DIAS_PEDIR_YA = 14;
export const DIAS_PROXIMO = 42;

export const ESTADOS = {
  cotizando: { label: "Cotizando", corto: "Cotiz.", tono: "cian" },
  pedido: { label: "Pedido", corto: "Pedido", tono: "naranja" },
  recibido: { label: "Recibido", corto: "Recibido", tono: "verde" },
  no_va: { label: "No va", corto: "No va", tono: "neutro" },
};
export const ORDEN_ESTADOS = ["cotizando", "pedido", "recibido", "no_va"];

export const PENDIENTES = {
  vencido: { label: "Vencido", tono: "rojo" },
  ya: { label: "Pedir ya", tono: "violeta" },
  proximo: { label: "Próximo", tono: "azul" },
  tiempo: { label: "Con tiempo", tono: "neutro" },
  confirmar: { label: "A confirmar", tono: "neutro" },
  sin_regla: { label: "Sin semana", tono: "neutro" },
  sin_desmolde: { label: "Sin desmolde", tono: "neutro" },
};

export function aFecha(value) {
  if (!value) return null;
  if (value instanceof Date) return new Date(value.getFullYear(), value.getMonth(), value.getDate());
  const [y, m, d] = String(value).slice(0, 10).split("-").map(Number);
  if (!y || !m || !d) return null;
  return new Date(y, m - 1, d);
}

export function isoFecha(fecha) {
  const d = aFecha(fecha);
  if (!d) return "";
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

export function sumarDias(fecha, dias) {
  const d = aFecha(fecha);
  if (!d) return null;
  d.setDate(d.getDate() + Math.round(dias));
  return d;
}

export function diasEntre(desde, hasta) {
  const a = aFecha(desde);
  const b = aFecha(hasta);
  if (!a || !b) return null;
  return Math.round((b - a) / MS_DIA);
}

/** Lunes de la semana de una fecha. */
export function inicioSemana(fecha) {
  const d = aFecha(fecha);
  d.setDate(d.getDate() - ((d.getDay() + 6) % 7));
  return d;
}

/** "K52" → "52", "37 GTX" → "37 GTX", "K43 Tender" → "43 TENDER". */
export function lineaDe(lineaNombre, codigo = "") {
  const base = String(lineaNombre || "").trim() || String(codigo || "").split("-")[0];
  const s = base.toUpperCase().replace(/\s+/g, " ").trim();
  return s.replace(/^K(?=\d)/, "") || "—";
}

/** Para ordenar líneas: primero las numéricas de menor a mayor. */
export function compararLineas(a, b) {
  const na = parseFloat(a);
  const nb = parseFloat(b);
  if (!Number.isNaN(na) && !Number.isNaN(nb) && na !== nb) return na - nb;
  if (!Number.isNaN(na) && Number.isNaN(nb)) return -1;
  if (Number.isNaN(na) && !Number.isNaN(nb)) return 1;
  return String(a).localeCompare(String(b), "es", { numeric: true });
}

export function etiquetaLinea(linea) {
  return /^\d/.test(linea) ? `K${linea}` : linea.charAt(0) + linea.slice(1).toLowerCase();
}

export function aplica(columna, linea) {
  return !Array.isArray(columna?.lineas) || columna.lineas.length === 0 || columna.lineas.includes(linea);
}

/** Semana de la columna en la línea: la de la línea manda sobre la general. */
export function semanaDe(semanas, columnaId, linea) {
  const k = `${columnaId}|${linea}`;
  if (semanas.has(k)) return { semana: Number(semanas.get(k)), deLinea: true };
  const g = `${columnaId}|*`;
  if (semanas.has(g)) return { semana: Number(semanas.get(g)), deLinea: false };
  return null;
}

/** −4 → "4 semanas antes del desmolde". */
export function semanaEnPalabras(semana) {
  const n = Number(semana);
  if (n === 0) return "la semana del desmolde";
  const a = Math.abs(n);
  const txt = Number.isInteger(a) ? String(a) : String(a).replace(".", ",");
  return `${txt} ${a === 1 ? "semana" : "semanas"} ${n < 0 ? "antes" : "después"} del desmolde`;
}

/**
 * Lo que muestra un casillero.
 *   obra:    { id, linea, desmolde (iso) }
 *   columna: { id, lineas }
 *   estado:  fila de compras_pizarra_estados o null
 * Devuelve { aplica, fecha, dias, clave, tono, estado, semana }.
 */
export function celda({ obra, columna, estado = null, semanas, hoy = new Date() }) {
  if (!aplica(columna, obra.linea)) return { aplica: false };
  const sem = semanaDe(semanas, columna.id, obra.linea);
  const desmolde = aFecha(obra.desmolde);
  const fecha = sem && desmolde ? sumarDias(desmolde, sem.semana * 7) : null;
  const dias = fecha ? diasEntre(hoy, fecha) : null;
  const base = { aplica: true, fecha, dias, semana: sem?.semana ?? null, semanaDeLinea: !!sem?.deLinea };

  if (estado?.estado && ESTADOS[estado.estado]) {
    const llegada = aFecha(estado.fecha_llegada);
    const diasLlegada = llegada ? diasEntre(hoy, llegada) : null;
    const llegadaVencida = estado.estado !== "recibido" && estado.estado !== "no_va" && diasLlegada != null && diasLlegada < 0;
    return {
      ...base,
      clave: estado.estado,
      tono: ESTADOS[estado.estado].tono,
      estado,
      llegada,
      diasLlegada,
      llegadaVencida,
    };
  }

  if (!sem) return { ...base, clave: "sin_regla", tono: "neutro" };
  if (!desmolde) return { ...base, clave: "sin_desmolde", tono: "neutro" };
  if (dias < 0) {
    const desmoldado = diasEntre(desmolde, hoy) > 0;
    if (desmoldado && dias < -SEMANAS_A_CONFIRMAR * 7) return { ...base, clave: "confirmar", tono: "neutro" };
    return { ...base, clave: "vencido", tono: "rojo" };
  }
  if (dias <= DIAS_PEDIR_YA) return { ...base, clave: "ya", tono: "violeta" };
  if (dias <= DIAS_PROXIMO) return { ...base, clave: "proximo", tono: "azul" };
  return { ...base, clave: "tiempo", tono: "neutro" };
}

export const CARRILES = [
  { clave: "atrasado", label: "Atrasado", tono: "rojo" },
  { clave: "semana", label: "Esta semana", tono: "violeta" },
  { clave: "proxima", label: "Próxima semana", tono: "azul" },
  { clave: "mes", label: "En 2 a 4 semanas", tono: "neutro" },
  { clave: "recibir", label: "Por recibir", tono: "naranja" },
];

/**
 * Agenda para el día a día: lo pendiente agrupado por cuándo hay que pedirlo
 * y, adentro, por proveedor o rubro (a un proveedor se le pide para varios
 * barcos a la vez). Lo pedido o cotizando va a "Por recibir".
 *   casilleros: [{ obra, columna, c }] con c = celda(...)
 */
export function armarAgenda(casilleros, hoy = new Date()) {
  const lunes = inicioSemana(hoy);
  const finSemana = sumarDias(lunes, 7);
  const finProxima = sumarDias(lunes, 14);
  const finMes = sumarDias(lunes, 35);
  const carriles = new Map(CARRILES.map((c) => [c.clave, new Map()]));

  for (const x of casilleros) {
    const { c } = x;
    if (!c?.aplica) continue;
    let carril = null;
    if (c.clave === "pedido" || c.clave === "cotizando") carril = "recibir";
    else if (c.clave === "vencido") carril = "atrasado";
    else if (["ya", "proximo", "tiempo"].includes(c.clave)) {
      if (c.fecha < finSemana) carril = "semana";
      else if (c.fecha < finProxima) carril = "proxima";
      else if (c.fecha < finMes) carril = "mes";
    }
    if (!carril) continue;
    const grupos = carriles.get(carril);
    if (!grupos.has(x.columna.id)) grupos.set(x.columna.id, { columna: x.columna, barcos: [] });
    grupos.get(x.columna.id).barcos.push(x);
  }

  const ordenBarco = (a, b) => {
    const fa = (a.c.llegada || a.c.fecha)?.getTime() ?? Infinity;
    const fb = (b.c.llegada || b.c.fecha)?.getTime() ?? Infinity;
    return fa - fb || String(a.obra.codigo).localeCompare(String(b.obra.codigo), "es", { numeric: true });
  };
  return CARRILES.map((carril) => {
    const grupos = [...carriles.get(carril.clave).values()]
      .map((g) => ({ ...g, barcos: g.barcos.sort(ordenBarco) }))
      .sort((a, b) => ordenBarco(a.barcos[0], b.barcos[0]) || a.columna.orden - b.columna.orden);
    return { ...carril, grupos, total: grupos.reduce((n, g) => n + g.barcos.length, 0) };
  });
}

// "Baron/Trimer", "Janored o 2001", "A, B", "A + B", "A y B": varias casas.
const SEPARA_PROVEEDORES = /\s*(?:[/,+]|\s+y\s+|\s+o\s+)\s*/i;

function partesProveedor(nombre) {
  return String(nombre || "").split(SEPARA_PROVEEDORES).map((s) => normalizarTexto(s)).filter(Boolean);
}

/** "Janored/2001" coincide con "Janored" y con "2001"; "Baron/Trimer" con los dos. */
export function coincideProveedor(columnaNombre, proveedor) {
  const a = partesProveedor(columnaNombre);
  const b = partesProveedor(proveedor);
  if (!a.length || !b.length) return false;
  if (normalizarTexto(columnaNombre) === normalizarTexto(proveedor)) return true;
  return b.some((p) => a.includes(p)) || a.some((p) => b.includes(p));
}

/**
 * Principal y alternativos de un producto, con la misma regla que la lista del
 * barco: manda el proveedor que eligió Compras ("Comprar en…") mientras no
 * haya un precio más nuevo; si no, el del último precio; si no, el de la
 * ficha. Los demás que lo vendieron, cotizaron o están vinculados quedan como
 * alternativos.
 *
 * @param {{ficha?: string, elegidoAt?: string|null, precios?: {fecha: string, nombre: string}[], vinculos?: string[]}} datos
 */
export function proveedoresDeProducto({ ficha = "", elegidoAt = null, precios = [], vinculos = [] } = {}) {
  const conNombre = precios.filter((p) => String(p?.nombre || "").trim());
  const ultimo = [...conNombre].sort((a, b) => String(b.fecha || "").localeCompare(String(a.fecha || "")))[0] || null;
  const elegidoVigente = elegidoAt && String(ficha || "").trim()
    && !(ultimo?.fecha && String(ultimo.fecha).slice(0, 10) > String(elegidoAt).slice(0, 10));
  const principal = elegidoVigente ? ficha : (ultimo?.nombre || ficha || "");
  const fuera = new Set(partesProveedor(principal));
  const alternativos = new Map();
  for (const nombre of [ficha, ...conNombre.map((p) => p.nombre), ...vinculos]) {
    for (const parte of String(nombre || "").split(SEPARA_PROVEEDORES)) {
      const limpio = parte.trim();
      const llave = normalizarTexto(limpio);
      if (!llave || fuera.has(llave) || alternativos.has(llave)) continue;
      alternativos.set(llave, limpio);
    }
  }
  return { principal, alternativos: [...alternativos.values()] };
}

/**
 * Reparte lo que falta en la lista de cada barco (las necesidades del
 * calendario de Compras) entre las columnas de la pizarra. Si hay una columna
 * del proveedor principal del ítem, va ahí; si no, a la de su rubro. Así un
 * ítem cuenta una sola vez.
 *
 * `proveedores` (opcional): material_id → { principal, alternativos }. Con eso
 * el principal es el mismo que muestra la lista del barco y, además, cada
 * columna de proveedor sabe qué otros ítems vende como alternativo (`tambien`).
 */
export function repartirItems(necesidades = [], columnas = [], proveedores = null) {
  const provs = columnas.filter((c) => c.tipo === "proveedor");
  const rubros = columnas.filter((c) => c.tipo !== "proveedor");
  const out = new Map();
  const tambien = new Map();
  const sumar = (mapa, k, n) => {
    if (!mapa.has(k)) mapa.set(k, []);
    mapa.get(k).push(n);
  };
  for (const original of necesidades) {
    const info = proveedores?.get(original.material_id) || null;
    let n = original;
    if (info) {
      const principal = info.principal || original.proveedor;
      // La ficha que trae la lista, si no es el principal, también lo vende.
      const ficha = String(original.proveedor || "").trim();
      const alternativos = ficha && !coincideProveedor(principal, ficha) && !info.alternativos.some((a) => coincideProveedor(a, ficha))
        ? [...info.alternativos, ficha]
        : info.alternativos;
      n = { ...original, proveedor: principal, alternativos };
    }
    const col = provs.find((c) => aplica(c, n.linea) && coincideProveedor(c.nombre, n.proveedor))
      || rubros.find((c) => aplica(c, n.linea) && normalizarTexto(c.nombre) === normalizarTexto(n.rubro));
    if (col) sumar(out, `${col.id}|${n.obraId}`, n);
    for (const c of provs) {
      if (c === col || !aplica(c, n.linea)) continue;
      if ((n.alternativos || []).some((alt) => coincideProveedor(c.nombre, alt))) sumar(tambien, `${c.id}|${n.obraId}`, n);
    }
  }
  for (const mapa of [out, tambien]) {
    for (const items of mapa.values()) items.sort((a, b) => String(a.descripcion).localeCompare(String(b.descripcion), "es"));
  }
  out.tambien = tambien;
  return out;
}

export function dm(fecha) {
  const d = aFecha(fecha);
  if (!d) return "—";
  return `${String(d.getDate()).padStart(2, "0")}/${String(d.getMonth() + 1).padStart(2, "0")}`;
}

export function diasTexto(dias) {
  if (dias == null) return "";
  if (dias === 0) return "hoy";
  if (dias === 1) return "mañana";
  if (dias === -1) return "ayer";
  const a = Math.abs(dias);
  const t = a >= 21 ? `${Math.round(a / 7)} sem` : `${a} d`;
  return dias < 0 ? `hace ${t}` : `en ${t}`;
}
