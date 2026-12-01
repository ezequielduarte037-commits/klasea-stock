/**
 * Material que se asignó a la obra desde el stock y después se devolvió.
 *
 * Asignar stock libre a una obra deja una fila transferencia_ingreso ("en
 * pañol" para la obra). Devolverlo al stock, o pasárselo a otra obra, deja una
 * transferencia_egreso. La lista tomaba el ingreso como estado de la fila y la
 * salida sólo como un saldo negativo que se descartaba: lo devuelto seguía
 * figurando "En pañol" para la obra. Pasó con toda la grifería cromada de la
 * 52-26, asignada el 13/11 y devuelta al stock el 01/12 cuando se definió otra.
 *
 * Acá cada salida se descuenta de lo que entró para la obra con el mismo
 * material (primero las asignaciones, después remitos y compras). Lo que queda
 * en cero sale de la lista y la fila vuelve a mostrar lo que pide la matriz. Si
 * sale más de lo que entró, el resto queda como estaba.
 */
import { rowIsAnulado } from "../../panol/panolMovimientos.js";

function toNum(v) {
  if (v === "" || v == null) return null;
  const n = Number(String(v).replace(",", "."));
  return Number.isFinite(n) ? n : null;
}

const anulada = (row) => rowIsAnulado({
  notas: row?.obs ?? row?.notas,
  egreso_nota: row?.egreso_nota,
  source: row?.source,
  recepcion_nota: row?.recepcion_nota,
  stock_nota: row?.stock_nota,
});

export function esAsignacionDeStock(row) {
  return String(row?.source || "").toLowerCase() === "transferencia_ingreso" && !anulada(row);
}

// Lo que entró a pañol para la obra por un remito, una compra o a mano.
// También se devuelve: la 52-25 liberó al stock el monocomando de cocina que
// había llegado por remito y la lista lo seguía dando en pañol.
function esRecepcion(row) {
  const source = String(row?.source || "").toLowerCase();
  if (!["remito", "compra", "manual"].includes(source) || anulada(row)) return false;
  return ["recibido", "parcial"].includes(String(row?.recepcion_estado || "").toLowerCase());
}

const esIngreso = (row) => esAsignacionDeStock(row) || esRecepcion(row);

// Sólo se puede devolver lo que sigue en el estante: lo que ya se retiró del
// ingreso no vuelve al stock (55-2: el horno entregado volvía a "en pañol"
// porque su remito pagaba la reasignación del otro horno a la 55-3).
function cantidadDeIngreso(row) {
  const recibido = toNum(row?.recepcion_cantidad_recibida);
  const cantidad = Math.max(0, toNum(row?.cantidad) || 0);
  const entro = esRecepcion(row) && recibido != null && recibido >= 0 ? Math.min(cantidad, recibido) : cantidad;
  const egresado = Math.max(0, toNum(row?.cantidad_egresada) || 0);
  if (String(row?.snapshot_estado || row?.estado || "").toLowerCase() === "egresado" && !(egresado > 0)) return 0;
  return Math.max(0, entro - egresado);
}

/** Salida del stock de la obra que no es una entrega a la obra misma. */
export function esSalidaDeStockDeObra(row) {
  if (String(row?.source || "").toLowerCase() !== "transferencia_egreso") return false;
  if (anulada(row)) return false;
  return !!(row?.liberaStockDeObra || row?.saleHaciaOtraObra);
}

const cantidadDeSalida = (row) => Math.abs(toNum(row?.cantidad_egresada) || toNum(row?.cantidad) || 0);

function conCantidad(row, cantidad) {
  const recibido = toNum(row?.recepcion_cantidad_recibida);
  const usado = Math.max(0, (toNum(row?.cantidad) || 0) - cantidad);
  return {
    ...row,
    cantidad,
    ...(recibido != null ? { recepcion_cantidad_recibida: String(Math.max(0, recibido - usado)) } : {}),
    ...(toNum(row?.cantidad_egresada) != null ? { cantidad_egresada: Math.min(toNum(row.cantidad_egresada), cantidad) } : {}),
  };
}

export function descontarLiberacionesDeStock(rows = [], { keyOf }) {
  const salidas = new Map();
  const asignado = new Map();
  rows.forEach((row, index) => {
    const key = keyOf(row, index);
    if (!key) return;
    if (esSalidaDeStockDeObra(row)) salidas.set(key, (salidas.get(key) || 0) + cantidadDeSalida(row));
    else if (esIngreso(row)) asignado.set(key, (asignado.get(key) || 0) + cantidadDeIngreso(row));
  });
  if (!salidas.size) return rows;

  // Lo que se descuenta en cada material: nunca más de lo asignado.
  const porDescontar = new Map();
  salidas.forEach((cantidad, key) => {
    const neto = Math.min(cantidad, asignado.get(key) || 0);
    if (neto > 0) porDescontar.set(key, neto);
  });
  if (!porDescontar.size) return rows;
  const asignacionesRestan = new Map(porDescontar);
  const salidasRestan = new Map(porDescontar);

  // Primero las asignaciones desde el stock, y de cada tipo la más nueva.
  const orden = rows
    .map((row, index) => ({ row, index }))
    .sort((a, b) => (esRecepcion(a.row) - esRecepcion(b.row))
      || new Date(b.row.created_at || 0) - new Date(a.row.created_at || 0));
  const resultado = [...rows];
  for (const { row, index } of orden) {
    const key = keyOf(row, index);
    const esSalida = esSalidaDeStockDeObra(row);
    if (!esSalida && !esIngreso(row)) continue;
    const restan = esSalida ? salidasRestan : asignacionesRestan;
    const pendiente = restan.get(key) || 0;
    if (!(pendiente > 0)) continue;
    const cantidad = esSalida ? cantidadDeSalida(row) : cantidadDeIngreso(row);
    const usado = Math.min(cantidad, pendiente);
    restan.set(key, pendiente - usado);
    if (!(usado > 0)) continue;
    const total = esSalida ? cantidad : Math.max(0, toNum(row.cantidad) || 0);
    resultado[index] = usado >= total
      ? { ...row, omitirMovimientoDeMatriz: true, devueltoAlStock: true }
      : conCantidad(row, total - usado);
  }
  return resultado.filter((row) => !row.devueltoAlStock);
}
