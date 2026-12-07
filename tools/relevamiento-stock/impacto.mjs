import fs from "node:fs";
import { rowDelta } from "../../src/features/panol/panolMovimientos.js";
const D = process.argv[2];
const L = (n) => JSON.parse(fs.readFileSync(`${D}/${n}.json`, "utf8"));
const snap = L("snap"), mats = L("mats"), items = L("envio_items"), envios = L("envios"), obras = L("obras");
const h = L("hallazgos");
const M = new Map(mats.map((m) => [m.id, m]));
const byDesc = new Map(mats.map((m) => [String(m.descripcion || "").slice(0, 60), m]));
const USD = 1645;
const precioUSD = (m) => { if (!m) return 0; const p = Number(m.precio_unitario) || 0; return m.moneda === "USD" ? p : p / USD; };
const fmt = (n) => Math.round(n).toLocaleString("es-AR");
const res = {};

// B: recibido de más → cuánto de eso sigue hoy en el estante
let bU = 0, bV = 0; const bL = [];
const filasPorItem = new Map();
for (const r of snap) if (r.panol_envio_item_id) (filasPorItem.get(r.panol_envio_item_id) || filasPorItem.set(r.panol_envio_item_id, []).get(r.panol_envio_item_id)).push(r);
for (const x of h.R2_recibido_de_mas) {
  const filas = filasPorItem.get(x.item) || [];
  const enEstante = filas.reduce((s, r) => s + Math.max(0, rowDelta(r)), 0);
  const fantasma = Math.min(x.de_mas, enEstante);
  const m = M.get(filas[0]?.material_id);
  bU += fantasma; bV += fantasma * precioUSD(m);
  bL.push(`${x.obra} | ${x.material} | aviso ${x.aviso} | entró ${x.entro} | sigue de más en estante: ${fantasma}`);
}
res.B = { casos: h.R2_recibido_de_mas.length, unidades_fantasma_hoy: bU, usd: fmt(bV), lista: bL };

// C: compras para stock que no entraron
const E = new Map(envios.map((e) => [e.id, e]));
let cU = 0, cV = 0; const cL = [];
for (const x of h.R9_aviso_recibido_sin_stock) {
  const it = items.find((i) => i.id === x.item);
  const m = M.get(it.material_id);
  const q = Number(it.cantidad_recibida ?? it.cantidad) || 0;
  const tipo = it.purchase_request_item_id ? "compra" : "aviso manual";
  cU += q; cV += q * precioUSD(m);
  cL.push(`${x.fecha} | ${tipo} | ${(E.get(it.envio_id)?.titulo || "").slice(0, 45)} | ${x.material} | ${q}`);
}
res.C = { casos: h.R9_aviso_recibido_sin_stock.length, con_compra: h.R9_aviso_recibido_sin_stock.filter((x) => items.find((i) => i.id === x.item).purchase_request_item_id).length, unidades: cU, usd: fmt(cV), lista: cL };

// F: stock en barcos terminados
let fU = 0, fV = 0; const fPorObra = {};
for (const x of h.R7_stock_en_obra_no_activa) { const m = byDesc.get(x.material); fU += x.stock; fV += x.stock * precioUSD(m); fPorObra[x.obra] = (fPorObra[x.obra] || 0) + 1; }
res.F = { renglones: h.R7_stock_en_obra_no_activa.length, unidades: fU, usd: fmt(fV), por_obra: fPorObra,
  top: h.R7_stock_en_obra_no_activa.map((x) => ({ ...x, usd: x.stock * precioUSD(byDesc.get(x.material)) })).sort((a, b) => b.usd - a.usd).slice(0, 15).map((x) => `${x.obra} | ${x.material} | ${x.stock} | US$ ${fmt(x.usd)}`) };

// G: más de lo que pide, ordenado por valor
const g = h.R8_mas_de_lo_que_pide.map((x) => { const m = byDesc.get(x.material); return { ...x, usd: Math.min(x.sobra, x.en_panol) * precioUSD(m) }; }).sort((a, b) => b.usd - a.usd);
res.G = { casos: g.length, usd: fmt(g.reduce((s, x) => s + x.usd, 0)), top: g.slice(0, 25).map((x) => `${x.obra} | ${x.material} | pide ${x.pide} | en pañol ${x.en_panol} | ya entregado ${x.ya_entregado} | US$ ${fmt(x.usd)}`) };
fs.writeFileSync(`${D}/impacto.json`, JSON.stringify(res, null, 1));
for (const [k, v] of Object.entries(res)) { console.log(`\n### ${k}`, JSON.stringify(Object.fromEntries(Object.entries(v).filter(([kk]) => !["lista", "top"].includes(kk))))); for (const l of (v.top || v.lista || []).slice(0, 25)) console.log("  ", l); }
