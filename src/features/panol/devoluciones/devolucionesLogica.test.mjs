import test from "node:test";
import assert from "node:assert/strict";
import {
  cantidadDevolvible, esSalidaDevolvible, ordenarSeguimiento, pareceSobrante, salidasParaDevolver,
} from "./devolucionesLogica.js";

const AHORA = new Date("2026-12-09T18:00:00Z").getTime();

// Forma real: perchas del 52-25 retiradas enteras desde un renglón de remito.
const perchas = {
  id: "perchas", material_id: "percha", descripcion: "Percha Epuyén 0166/L2 · NEGRO", obra_id: "o5225",
  source: "remito", estado: "egresado", recepcion_estado: "recibido", cantidad: 2, cantidad_egresada: 2,
  retirado_por: "Juan Pérez", stock_sede: "Chubut", egreso_at: "2026-12-05T12:00:00Z",
};
// Retiro parcial (fila hija) del conteo físico.
const parcial = {
  id: "parcial", material_id: "chromecast", descripcion: "CHROMECAST ONN 4K", obra_id: "o4330",
  source: "historial_retiro_parcial", estado: "egresado", cantidad: 1, cantidad_egresada: 1,
  stock_sede: "Chubut", egreso_at: "2026-10-20T12:00:00Z",
};
// Liberación a stock: no salió nada del pañol.
const liberacion = {
  id: "liberacion", material_id: "faro", obra_id: "o5224", obra_origen_id: "o5224",
  source: "transferencia_egreso", tipo_label: "Liberado de obra", estado: "egresado",
  cantidad: 1, cantidad_egresada: 1, stock_sede: "Chubut", egreso_at: "2026-12-08T12:00:00Z",
};
const anulada = { ...perchas, id: "anulada", egreso_nota: "[anulado] error de carga" };
const enStock = { id: "stock", material_id: "percha", source: "stock_general", estado: "en_panol", recepcion_estado: "recibido", cantidad: 4 };

const obraById = new Map([["o5225", { codigo: "52-25" }], ["o4330", { codigo: "43-30" }], ["o5224", { codigo: "52-24" }]]);

test("sólo puede volver lo que salió del pañol", () => {
  assert.equal(esSalidaDevolvible(perchas), true);
  assert.equal(esSalidaDevolvible(parcial), true);
  assert.equal(esSalidaDevolvible(liberacion), false);
  assert.equal(esSalidaDevolvible(anulada), false);
  assert.equal(esSalidaDevolvible(enStock), false);
});

test("lo que ya volvió se descuenta de lo que salió", () => {
  assert.deepEqual(cantidadDevolvible(perchas, 0), { salio: 2, yaVolvio: 0, disponible: 2 });
  assert.deepEqual(cantidadDevolvible(perchas, 1.5), { salio: 2, yaVolvio: 1.5, disponible: 0.5 });
  assert.equal(cantidadDevolvible(perchas, 3).disponible, 0);
});

test("sin búsqueda muestra las salidas recientes; con búsqueda, también las viejas", () => {
  const rows = [perchas, parcial, liberacion, anulada, enStock];
  const recientes = salidasParaDevolver(rows, { obraById, ahora: AHORA });
  assert.deepEqual(recientes.salidas.map((s) => s.row.id), ["perchas"]);
  assert.equal(recientes.salidas[0].destino, "52-25");

  const buscadas = salidasParaDevolver(rows, { obraById, ahora: AHORA, texto: "chromecast 43-30" });
  assert.deepEqual(buscadas.salidas.map((s) => s.row.id), ["parcial"]);

  const porPersona = salidasParaDevolver(rows, { obraById, ahora: AHORA, texto: "perez" });
  assert.deepEqual(porPersona.salidas.map((s) => s.row.id), ["perchas"]);
});

test("una salida que ya volvió entera no se ofrece más", () => {
  const devoluciones = [{ snapshot_id: "perchas", cantidad: "2.000" }];
  const res = salidasParaDevolver([perchas], { obraById, ahora: AHORA, devoluciones });
  assert.equal(res.total, 0);
});

test("el seguimiento separa abiertas por estado y lo que volvió al stock", () => {
  const devs = [
    { id: "a", estado: "devuelto", devuelto_at: "2026-12-01" },
    { id: "b", estado: "devuelto", devuelto_at: "2026-11-01" },
    { id: "c", estado: "en_reparacion", devuelto_at: "2026-11-10" },
    { id: "d", estado: "a_stock", devuelto_at: "2026-12-09", cerrado_at: "2026-12-09T10:00:00Z" },
    { id: "e", estado: "reparado", stock_snapshot_id: "s1", devuelto_at: "2026-11-20", cerrado_at: "2026-12-02T10:00:00Z" },
    { id: "f", estado: "reparado", devuelto_at: "2026-11-20", cerrado_at: "2026-12-02T10:00:00Z" },
    { id: "g", estado: "a_stock", devuelto_at: "2026-09-01", cerrado_at: "2026-09-01T10:00:00Z" },
  ];
  const { abiertas, alStock, totalAbiertas } = ordenarSeguimiento(devs, { ahora: AHORA });
  assert.equal(totalAbiertas, 3);
  assert.deepEqual(abiertas.get("devuelto").map((d) => d.id), ["b", "a"]);
  assert.deepEqual(alStock.map((d) => d.id), ["d", "e"]);
});

test("pista de sobrante en las cargadas por el camino viejo", () => {
  assert.equal(pareceSobrante({ estado: "devuelto", motivo: "sobrante" }), true);
  assert.equal(pareceSobrante({ estado: "esperando_reposicion", motivo: "otro", detalle: "no lleva esa parrilla" }), true);
  assert.equal(pareceSobrante({ estado: "devuelto", motivo: "defectuoso", detalle: "NO ERAN" }), true);
  assert.equal(pareceSobrante({ estado: "devuelto", motivo: "otro", detalle: "ESTABA ASIGNADO DE MAS." }), true);
  assert.equal(pareceSobrante({ estado: "esperando_reposicion", motivo: "otro", detalle: "RAYADO" }), false);
  assert.equal(pareceSobrante({ estado: "devuelto", motivo: "defectuoso", detalle: "NO FUNCIONA" }), false);
  assert.equal(pareceSobrante({ estado: "a_stock", motivo: "sobrante" }), false);
});
