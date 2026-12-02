import { useRef, useState } from "react";
import { descartarCargaDeFoto, subirFotoPropuesta, urlFotoPropuesta } from "./fotoPropuestaApi";

export default function FotoPropuesta({ path, onChange, revision }) {
  const archivo = useRef(null);
  const camara = useRef(null);
  const dialogo = useRef(null);
  const carga = useRef(null);
  const [error, setError] = useState("");
  const url = urlFotoPropuesta(path);

  function cancelar() {
    carga.current = null;
    dialogo.current?.close();
  }

  async function elegir(e) {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file) return;
    const intento = Symbol();
    carga.current = intento;
    setError("");
    dialogo.current.showModal();
    try {
      const ruta = await subirFotoPropuesta(file);
      if (carga.current === intento && dialogo.current?.open) onChange(ruta);
      else await descartarCargaDeFoto(ruta);
    } catch (err) {
      if (carga.current === intento && dialogo.current?.open) {
        setError(err.message || "No se pudo adjuntar la foto. Volvé a elegirla.");
      }
    } finally {
      if (carga.current === intento) cancelar();
    }
  }

  if (revision && !url) return null;
  return (
    <div style={{ gridColumn: "1 / -1", display: "grid", gap: 6 }}>
      <span>Foto del producto</span>
      {url && <a href={url} target="_blank" rel="noreferrer" aria-label="Abrir foto del producto">
        <img src={url} alt="Foto propuesta por Pañol" style={{ display: "block", maxWidth: "100%", height: 110, objectFit: "contain" }} />
      </a>}
      <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
        {!revision && <>
          <input ref={archivo} hidden type="file" accept="image/*" onChange={elegir} />
          <input ref={camara} hidden type="file" accept="image/*" capture="environment" onChange={elegir} />
          <button type="button" className="ui-btn" onClick={() => archivo.current.click()}>{url ? "Cambiar foto" : "Adjuntar foto"}</button>
          <button type="button" className="ui-btn" onClick={() => camara.current.click()}>Sacar foto</button>
        </>}
        {url && !revision && <button type="button" className="ui-btn" onClick={() => onChange("")}>Quitar foto</button>}
      </div>
      {error && <span role="alert">{error}</span>}
      <dialog ref={dialogo} aria-label="Subiendo foto" onCancel={cancelar} onKeyDown={(e) => e.stopPropagation()}>
        <p role="status">Subiendo foto…</p>
        <button type="button" className="ui-btn" onClick={cancelar}>Cancelar</button>
      </dialog>
    </div>
  );
}
