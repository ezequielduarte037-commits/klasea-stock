import test from "node:test";
import assert from "node:assert/strict";
import { importeDeReferencia, referenciasCompra } from "./costosCompra.js";

const lam = (id, extra = {}) => ({ id, material_id: `m-${id}`, catalog_source: "laminacion", quantity: "20", unit: "unidad", ...extra });

test("laminación toma el precio de su circuito, no el del pañol", () => {
  const secundarios = new Map([["laminacion:m-1", { id: "m-1", precio_unitario: "330", moneda: "USD", unidad_medida: "unidad" }]]);
  const panol = [{ id: "m-1", precio_unitario: 1, moneda: "ARS", unidad_medida: "unidad" }];
  const refs = referenciasCompra([lam(1)], [], panol, secundarios);
  assert.deepEqual(refs[1], { precio: 330, moneda: "USD", cantidad: 20, unidad: "unidad", origen: "Precio de Laminación" });
  assert.equal(importeDeReferencia(refs[1], { venta: 1000 }), 6600000);
});

test("sin precio en Laminación, o con otra unidad, queda para cargar a mano", () => {
  const secundarios = new Map([["laminacion:m-2", { id: "m-2", precio_unitario: "10", moneda: "USD", unidad_medida: "kg" }]]);
  const refs = referenciasCompra([lam(1), lam(2)], [], [], secundarios);
  assert.deepEqual(refs, {});
});

test("una compra anterior le gana al precio de Laminación", () => {
  const secundarios = new Map([["laminacion:m-1", { id: "m-1", precio_unitario: "330", moneda: "USD", unidad_medida: "unidad" }]]);
  const historial = [{ material_id: "m-1", catalog_source: "laminacion", quantity: "2", unit: "unidad", actual_amount: 1000 }];
  const refs = referenciasCompra([lam(1)], historial, [], secundarios);
  assert.equal(refs[1].origen, "Última compra");
  assert.equal(refs[1].precio, 500);
});

test("madera usa el catálogo «maderas»", () => {
  const secundarios = new Map([["madera:m-3", { id: "m-3", precio_unitario: "50000", moneda: "ARS", unidad_medida: "placa" }]]);
  const refs = referenciasCompra([{ id: 3, material_id: "m-3", catalog_source: "madera", quantity: "2", unit: "placa" }], [], [], secundarios);
  assert.equal(refs[3].origen, "Precio de Maderas");
});
