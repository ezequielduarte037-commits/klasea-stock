import FotoPropuesta from "./FotoPropuesta";

export default function DatosComercialesFicha({ datos = {}, onChange, revision = false }) {
  const campo = { display: "grid", gap: 4, minWidth: 0 };
  return (
    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(min(100%, 135px), 1fr))", gap: 8 }}>
      <label style={campo}>Proveedor
        <input className="ui-input" value={datos.proveedor || ""} maxLength={200} onChange={(e) => onChange({ proveedor: e.target.value })} />
      </label>
      <label style={campo}>Precio unitario
        <input className="ui-input" type="number" min="0" step="any" inputMode="decimal" value={datos.precio_unitario ?? ""} onChange={(e) => onChange({ precio_unitario: e.target.value })} />
      </label>
      <label style={campo}>Moneda
        <select className="ui-input" value={datos.moneda || "ARS"} onChange={(e) => onChange({ moneda: e.target.value })}>
          <option>ARS</option><option>USD</option>
        </select>
      </label>
      <label style={{ ...campo, gridColumn: "1 / -1" }}>Observaciones
        <textarea className="ui-input" value={datos.notas || ""} maxLength={2000} rows={2} placeholder="Marca, modelo u otros datos del producto" onChange={(e) => onChange({ notas: e.target.value })} />
      </label>
      <FotoPropuesta path={datos.foto_path} onChange={(foto_path) => onChange({ foto_path })} revision={revision} />
    </div>
  );
}
