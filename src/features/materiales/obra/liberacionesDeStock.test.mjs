import test from "node:test";
import assert from "node:assert/strict";
import { descontarLiberacionesDeStock } from "./liberacionesDeStock.js";

const keyOf = (r) => r.materialId;
const matriz = { id:"m", materialId:"percha", source:"matriz", cantidad:1, snapshot_estado:"pendiente" };
const asignacion = (extra={}) => ({ id:"in", materialId:"percha", source:"transferencia_ingreso", cantidad:2, snapshot_estado:"en_panol", recepcion_estado:"recibido", created_at:"2026-11-13", ...extra });
const devolucion = (extra={}) => ({ id:"out", materialId:"percha", source:"transferencia_egreso", cantidad:2, cantidad_egresada:2, snapshot_estado:"egresado", liberaStockDeObra:true, created_at:"2026-12-01", ...extra });

test("52-26: la grifería devuelta al stock deja de figurar en pañol para la obra",()=>{
  const rows=descontarLiberacionesDeStock([matriz,asignacion(),devolucion()],{keyOf});
  assert.deepEqual(rows.map(r=>r.id),["m"]);
});
test("devolver una parte deja asignado el resto",()=>{
  const rows=descontarLiberacionesDeStock([matriz,asignacion({cantidad:3}),devolucion({cantidad:1,cantidad_egresada:1})],{keyOf});
  assert.deepEqual(rows.map(r=>[r.id,r.cantidad]),[["m",1],["in",2]]);
});
test("pasar a otra obra también descuenta la asignación",()=>{
  const rows=descontarLiberacionesDeStock([asignacion(),devolucion({liberaStockDeObra:false,saleHaciaOtraObra:true})],{keyOf});
  assert.equal(rows.length,0);
});
test("si sale más de lo asignado, el resto de la salida queda para el ledger",()=>{
  const rows=descontarLiberacionesDeStock([asignacion({cantidad:1}),devolucion({cantidad:3,cantidad_egresada:3})],{keyOf});
  assert.deepEqual(rows.map(r=>[r.id,r.cantidad,r.cantidad_egresada]),[["out",2,2]]);
});
test("un traslado entre sedes o una salida anulada no descuentan",()=>{
  const sede=devolucion({source:"transferencia_egreso_sede"});
  const anulada=devolucion({egreso_nota:"[anulado] error"});
  assert.equal(descontarLiberacionesDeStock([asignacion(),sede],{keyOf}).length,2);
  assert.equal(descontarLiberacionesDeStock([asignacion(),anulada],{keyOf}).length,2);
});
test("una entrega a la misma obra no es devolución",()=>{
  const entrega=devolucion({liberaStockDeObra:false,saleHaciaOtraObra:false});
  assert.equal(descontarLiberacionesDeStock([asignacion(),entrega],{keyOf}).length,2);
});
test("52-25: lo que llegó por remito y se liberó al stock tampoco sigue en pañol",()=>{
  const remito={ id:"rem", materialId:"percha", source:"remito", cantidad:1, recepcion_estado:"recibido", snapshot_estado:"en_panol", created_at:"2026-08-20" };
  const rows=descontarLiberacionesDeStock([remito,devolucion({cantidad:1,cantidad_egresada:1})],{keyOf});
  assert.equal(rows.length,0);
});
test("primero se devuelve la asignación y después el remito",()=>{
  const remito={ id:"rem", materialId:"percha", source:"remito", cantidad:1, recepcion_estado:"recibido", created_at:"2026-12-10" };
  const rows=descontarLiberacionesDeStock([remito,asignacion({cantidad:1}),devolucion({cantidad:1,cantidad_egresada:1})],{keyOf});
  assert.deepEqual(rows.map(r=>r.id),["rem"]);
});
test("55-2: lo ya retirado no paga una reasignación; la paga lo que sigue en pañol",()=>{
  const remito={ id:"rem", materialId:"horno", source:"remito", cantidad:1, cantidad_egresada:1, recepcion_estado:"recibido", recepcion_cantidad_recibida:"1", snapshot_estado:"egresado", created_at:"2026-08-19" };
  const manual={ id:"man", materialId:"horno", source:"manual", cantidad:1, recepcion_estado:"recibido", snapshot_estado:"en_panol", created_at:"2026-08-25" };
  const reasig=devolucion({ id:"out", materialId:"horno", cantidad:1, cantidad_egresada:1, liberaStockDeObra:false, saleHaciaOtraObra:true });
  assert.deepEqual(descontarLiberacionesDeStock([remito,manual,reasig],{keyOf}).map(r=>r.id),["rem"]);
});
test("una asignación con parte retirada sólo devuelve lo que queda",()=>{
  const rows=descontarLiberacionesDeStock([asignacion({cantidad:3,cantidad_egresada:1}),devolucion({cantidad:2,cantidad_egresada:2})],{keyOf});
  assert.deepEqual(rows.map(r=>[r.id,r.cantidad,r.cantidad_egresada]),[["in",1,1]]);
});
