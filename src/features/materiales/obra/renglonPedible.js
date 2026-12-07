// Qué renglón de la obra puede quedar "pedido" al mandar un pedido a Compras.
//
// Lo que ya está en el pañol o ya se retiró no vuelve a "pedido": el stock se
// calcula con esos renglones y la lista mostraba como pedido algo entregado
// (neón 55-2, 25/11). La base tiene el mismo candado (panol_candado_renglon).

const ANTES_DEL_PANOL = new Set(["", "pendiente", "pedido", "comprado", "cancelado"]);
const RECIBIDO = new Set(["recibido", "parcial"]);

export function renglonSePuedePedir(snapshotRow) {
  if (!snapshotRow) return false;
  const estado = String(snapshotRow.estado || "").trim().toLowerCase();
  if (!ANTES_DEL_PANOL.has(estado)) return false;
  if (RECIBIDO.has(String(snapshotRow.recepcion_estado || "").trim().toLowerCase())) return false;
  if (Number(snapshotRow.cantidad_egresada || 0) > 0) return false;
  if (snapshotRow.egreso_at) return false;
  return true;
}

/** El primer id que todavía se puede pedir, o null si todos ya están en el pañol. */
export function primerRenglonPedible(ids = [], snapshotRows = []) {
  const porId = new Map((snapshotRows || []).map((row) => [row.id, row]));
  return ids.find((id) => renglonSePuedePedir(porId.get(id))) || null;
}
