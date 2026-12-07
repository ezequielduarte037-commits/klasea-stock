// Relevamiento de reglas del stock de pañol sobre una copia de solo lectura.
// Usa la cuenta de stock de la app (panolMovimientos.js).
import fs from "node:fs";
import path from "node:path";
import {
  rowDelta, rowCountsAsStock, rowIsEgreso, rowIsAnulado, rowSource,
} from "../../src/features/panol/panolMovimientos.js";

const D = process.argv[2];
const load = (n) => JSON.parse(fs.readFileSync(path.join(D, `${n}.json`), "utf8"));
const snap = load("snap"), audit = load("audit"), envioItems = load("envio_items"), envios = load("envios");
const obras = load("obras"), modelo = load("modelo"), mats = load("mats"), users = load("users");

const num = (v) => { const n = Number(String(v ?? "").replace(",", ".")); return Number.isFinite(n) ? n : 0; };
const jv = (v) => (v && typeof v === "object" ? v : v); // jsonb ya viene parseado
const obraById = new Map(obras.map((o) => [o.id, o]));
const matById = new Map(mats.map((m) => [m.id, m]));
const userById = new Map(users.map((u) => [u.id, u.email.replace("@klasea.local", "")]));
const rowById = new Map(snap.map((r) => [r.id, r]));
const oc = (id) => obraById.get(id)?.codigo || (id ? "?" : "libre");
const desc = (r) => (matById.get(r.material_id)?.descripcion || r.descripcion || "").slice(0, 60);
const esConsumible = (r) => !!matById.get(r.material_id)?.es_consumible;
const t = (s) => new Date(s).getTime();

const out = {};
const add = (k, item) => { (out[k] ??= []).push(item); };

// ── Historia de estado por renglón (para saber cómo estaba en cada cambio) ──
const auditByRow = new Map();
for (const a of audit) {
  if (!auditByRow.has(a.snapshot_id)) auditByRow.set(a.snapshot_id, []);
  auditByRow.get(a.snapshot_id).push(a);
}
for (const list of auditByRow.values()) list.sort((a, b) => t(a.created_at) - t(b.created_at) || (a.valor_anterior == null) - (b.valor_anterior == null));
function campoEn(row, campo, momento) {
  // Valor del campo justo antes de `momento`.
  const list = (auditByRow.get(row.id) || []).filter((a) => a.campo === campo);
  const despues = list.find((a) => t(a.created_at) >= momento);
  if (despues) return despues.valor_anterior;
  return row[campo];
}
const IN_STOCK = new Set(["en_panol", "recibido", "parcial"]);
function eraStock(row, momento) {
  const estado = campoEn(row, "estado", momento);
  const rec = campoEn(row, "recepcion_estado", momento);
  return rowCountsAsStock({ ...row, estado, recepcion_estado: rec });
}

// Egresos/hijas por material y momento (para reconocer bajas legítimas de cantidad).
const egresosPorMaterial = new Map();
for (const r of snap) {
  const s = rowSource(r);
  if (rowIsEgreso(r) || s === "historial_retiro_parcial" || s.startsWith("transferencia") || s === "reclasificacion_egreso") {
    const k = r.material_id;
    if (!egresosPorMaterial.has(k)) egresosPorMaterial.set(k, []);
    egresosPorMaterial.get(k).push(t(r.created_at));
  }
}
const hayEgresoCerca = (mat, momento) => (egresosPorMaterial.get(mat) || []).some((x) => Math.abs(x - momento) < 5000);

// ── R1. Cantidad cambiada en un renglón que ya era stock ──
for (const a of audit) {
  if (a.campo !== "cantidad") continue;
  const row = rowById.get(a.snapshot_id);
  if (!row) continue;
  const momento = t(a.created_at);
  const antes = num(jv(a.valor_anterior)), despues = num(jv(a.valor_nuevo));
  if (!eraStock(row, momento)) continue;
  if (a.origen?.startsWith("regularizacion_")) continue; // correcciones hechas a propósito
  const baja = despues < antes;
  if (baja && hayEgresoCerca(row.material_id, momento)) continue; // retiro parcial: la madre baja
  add("R1_cantidad_cambiada_en_stock", {
    id: row.id, obra: oc(row.obra_id), material: desc(row), fecha: a.created_at.slice(0, 10),
    antes, despues, delta: despues - antes, origen: a.origen, quien: userById.get(a.actor_id) || "-",
    nota: (a.nota || "").slice(0, 80), consumible: esConsumible(row),
  });
}

// ── R2. Recibido de más respecto del aviso ──
const filasPorItem = new Map();
for (const r of snap) if (r.panol_envio_item_id) {
  if (!filasPorItem.has(r.panol_envio_item_id)) filasPorItem.set(r.panol_envio_item_id, []);
  filasPorItem.get(r.panol_envio_item_id).push(r);
}
for (const it of envioItems) {
  const filas = (filasPorItem.get(it.id) || []).filter((r) => !rowIsEgreso(r) && rowSource(r) !== "historial_retiro_parcial");
  if (!filas.length) continue;
  const aviso = it.cantidad_recibida != null ? num(it.cantidad_recibida) : num(it.cantidad);
  // Lo que entró por esos renglones: lo que queda + lo que se retiró de ellos.
  const entro = filas.filter((r) => ["en_panol", "recibido", "parcial", "egresado"].includes(r.estado))
    .reduce((s, r) => s + (r.estado === "egresado" ? Math.max(num(r.cantidad), num(r.cantidad_egresada)) : num(r.cantidad) + num(r.cantidad_egresada)), 0);
  if (aviso > 0 && entro > aviso + 1e-9) {
    const r = filas[0];
    add("R2_recibido_de_mas", {
      item: it.id, obra: oc(r.obra_id), material: desc(r), aviso, entro, de_mas: entro - aviso,
      envio: envios.find((e) => e.id === it.envio_id)?.titulo?.slice(0, 50), fecha: (it.marcado_at || it.created_at || "").slice(0, 10),
      consumible: esConsumible(r),
    });
  }
}

// ── R3. Egresos que no restan (cantidad egresada 0) ──
for (const r of snap) {
  if (rowIsEgreso(r) && rowDelta(r) === 0 && !rowIsAnulado(r)) {
    add("R3_egreso_que_no_resta", { id: r.id, obra: oc(r.obra_id), material: desc(r), source: r.source, cantidad: r.cantidad, egresada: r.cantidad_egresada, fecha: r.created_at.slice(0, 10) });
  }
}

// ── R4. Retirado que volvió atrás (egresado → otro estado) ──
for (const a of audit) {
  if (a.campo !== "estado" || jv(a.valor_anterior) !== "egresado") continue;
  const nuevo = jv(a.valor_nuevo);
  if (nuevo === "egresado") continue;
  const row = rowById.get(a.snapshot_id);
  if (!row) continue;
  add("R4_retirado_volvio_atras", {
    id: row.id, obra: oc(row.obra_id), material: desc(row), fecha: a.created_at.slice(0, 10), a: nuevo,
    origen: a.origen, quien: userById.get(a.actor_id) || "-", hoy: row.estado, anulado: rowIsAnulado(row),
  });
}

// ── R5. Estados que no cierran entre la lista y el pañol ──
for (const r of snap) {
  if (rowSource(r) === "ajuste_ubicacion") continue;
  const rec = String(r.recepcion_estado || "");
  if (["recibido", "parcial"].includes(rec) && ["pendiente", "pedido", "comprado"].includes(r.estado)) {
    add("R5a_recibido_pero_no_cuenta", { id: r.id, obra: oc(r.obra_id), material: desc(r), estado: r.estado, rec, cantidad: r.cantidad });
  }
  if (IN_STOCK.has(r.estado) && !rowCountsAsStock(r) && !["panol_envio_pendiente"].includes(rowSource(r))) {
    add("R5b_en_panol_sin_contar", { id: r.id, obra: oc(r.obra_id), material: desc(r), source: r.source, estado: r.estado, rec: rec || "-", cantidad: r.cantidad, consumible: esConsumible(r) });
  }
}

// ── R6. Stock negativo ──
const porMat = new Map(), porMatSede = new Map(), porMatObra = new Map();
const sumar = (m, k, v) => m.set(k, (m.get(k) || 0) + v);
for (const r of snap) {
  if (!r.material_id) continue;
  const d = rowDelta(r);
  if (!d) continue;
  sumar(porMat, r.material_id, d);
  sumar(porMatSede, `${r.material_id}|${r.stock_sede || "Sin sede"}`, d);
  sumar(porMatObra, `${r.material_id}|${r.obra_id || ""}`, d);
}
for (const [k, v] of porMat) if (v < -1e-9) add("R6a_stock_negativo_total", { material: matById.get(k)?.descripcion?.slice(0, 60) || k, stock: +v.toFixed(3), consumible: !!matById.get(k)?.es_consumible });
for (const [k, v] of porMatSede) if (v < -1e-9) { const [m, sede] = k.split("|"); if ((porMat.get(m) || 0) >= 0) add("R6b_stock_negativo_en_sede", { material: matById.get(m)?.descripcion?.slice(0, 60) || m, sede, stock: +v.toFixed(3) }); }
for (const [k, v] of porMatObra) if (v < -1e-9) { const [m, o] = k.split("|"); add("R6c_stock_negativo_en_obra", { material: matById.get(m)?.descripcion?.slice(0, 60) || m, obra: oc(o || null), stock: +v.toFixed(3) }); }

// ── R7. Stock asignado a barcos terminados ──
for (const [k, v] of porMatObra) {
  const [m, o] = k.split("|");
  const obra = obraById.get(o);
  if (v > 1e-9 && obra && obra.estado !== "activa") add("R7_stock_en_obra_no_activa", { obra: obra.codigo, estado: obra.estado, material: matById.get(m)?.descripcion?.slice(0, 60) || m, stock: +v.toFixed(3) });
}

// ── R8. Más asignado a la obra de lo que pide (posible doble carga) ──
const necesidad = new Map(), entregado = new Map();
for (const r of snap) {
  if (!r.obra_id || !r.material_id) continue;
  const key = `${r.requisito_material_id || r.material_id}|${r.obra_id}`;
  const s = rowSource(r);
  if (["matriz", "adicional_obra", "addon", "condicionante", "obra_matriz", "manual"].includes(s) && r.estado !== "cancelado") {
    sumar(necesidad, key, num(r.cantidad) + (r.estado === "egresado" ? 0 : num(r.cantidad_egresada)));
  }
}
const asignado = new Map();
for (const r of snap) {
  if (!r.obra_id || !r.material_id) continue;
  const key = `${r.requisito_material_id || r.material_id}|${r.obra_id}`;
  const d = rowDelta(r);
  if (d) sumar(asignado, key, d);
  const s = rowSource(r);
  if (r.estado === "egresado" && !rowIsEgreso(r) && !(rowIsAnulado(r) && s !== "historial_retiro_parcial")) sumar(entregado, key, num(r.cantidad));
  if (rowIsEgreso(r) && !rowIsAnulado(r)) sumar(entregado, key, Math.abs(d));
}
for (const [key, nec] of necesidad) {
  const [m, o] = key.split("|");
  const obra = obraById.get(o);
  if (!obra || obra.estado !== "activa" || !(nec > 0)) continue;
  if (matById.get(m)?.es_consumible) continue;
  const enPanol = Math.max(0, asignado.get(key) || 0);
  if (enPanol <= 0) continue;
  const total = enPanol + (entregado.get(key) || 0);
  if (total > nec + 1e-9) add("R8_mas_de_lo_que_pide", { obra: obra.codigo, material: matById.get(m)?.descripcion?.slice(0, 60) || m, pide: nec, en_panol: +enPanol.toFixed(3), ya_entregado: +(entregado.get(key) || 0).toFixed(3), sobra: +(total - nec).toFixed(3) });
}

// ── R9. Avisos recibidos sin ingreso al stock ──
const envioById = new Map(envios.map((e) => [e.id, e]));
const itemsConFila = new Set(snap.filter((r) => r.panol_envio_item_id).map((r) => r.panol_envio_item_id));
for (const it of envioItems) {
  const e = envioById.get(it.envio_id);
  if (it.estado !== "recibido") continue;
  if (String(e?.recibido_at || it.created_at || "") < "2026-07-10") continue; // antes del conteo inicial
  if (itemsConFila.has(it.id)) continue;
  if (it.obra_snapshot_item_id && rowById.has(it.obra_snapshot_item_id) && rowCountsAsStock(rowById.get(it.obra_snapshot_item_id))) continue;
  if (it.obra_snapshot_item_id && rowById.get(it.obra_snapshot_item_id)?.estado === "egresado") continue;
  add("R9_aviso_recibido_sin_stock", { item: it.id, envio: e?.titulo?.slice(0, 50), origen: e?.origen, material: (it.descripcion || "").slice(0, 60), cantidad: it.cantidad, fecha: (e?.recibido_at || it.created_at || "").slice(0, 10), vinculado: !!it.obra_snapshot_item_id });
}

// ── R10. Renglones raros ──
for (const r of snap) {
  const d = rowDelta(r);
  if (rowCountsAsStock(r) && !(num(r.cantidad) > 0) && rowSource(r) !== "ajuste_ubicacion") add("R10a_stock_con_cantidad_cero", { id: r.id, obra: oc(r.obra_id), material: desc(r), source: r.source, cantidad: r.cantidad });
  if (d && !r.material_id) add("R10b_stock_sin_producto", { id: r.id, obra: oc(r.obra_id), material: (r.descripcion || "").slice(0, 60), source: r.source, delta: d });
  if (rowIsAnulado(r) && d !== 0) add("R10c_anulado_que_cuenta", { id: r.id, obra: oc(r.obra_id), material: desc(r), source: r.source, delta: d });
}

// ── Resumen ──
const resumen = Object.fromEntries(Object.entries(out).map(([k, v]) => [k, v.length]));
fs.writeFileSync(path.join(D, "hallazgos.json"), JSON.stringify(out, null, 1));
console.log(JSON.stringify(resumen, null, 1));
