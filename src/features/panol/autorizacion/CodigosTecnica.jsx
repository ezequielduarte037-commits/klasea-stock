import { useCallback, useEffect, useState } from "react";
import { Check, Copy, Loader2, MessageCircle, Plus, Ticket, X } from "lucide-react";
import { anularCodigo, fetchMisCodigos, generarCodigo, nombreDeUsuario } from "./autorizacionApi";

const hora = (iso) => {
  const d = new Date(iso);
  const hoy = new Date();
  const hh = `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
  if (d.toDateString() === hoy.toDateString()) return `hoy ${hh}`;
  const manana = new Date(hoy); manana.setDate(hoy.getDate() + 1);
  if (d.toDateString() === manana.toDateString()) return `mañana ${hh}`;
  return `${d.getDate()}/${d.getMonth() + 1} ${hh}`;
};

const separado = (codigo) => `${codigo.slice(0, 3)} ${codigo.slice(3)}`;

function textoUso(c) {
  if (c.estado === "anulado") return "Anulado";
  if (c.estado === "vencido") return "Venció sin usarse";
  const quien = c.panolero ? ` · lo usó ${nombreDeUsuario(c.panolero)}` : "";
  if (c.tipo === "tarjeta") return `Para dar una tarjeta${quien}`;
  return `Retiro de ${c.empleado || "—"}${quien}`;
}

/**
 * Códigos de un solo uso para pasarle al pañol en vez del PIN personal. El
 * pañolero lo escribe donde va el PIN; sirve una vez y vence a las 24 horas.
 */
export default function CodigosTecnica({ toast }) {
  const [codigos, setCodigos] = useState(null);
  const [generando, setGenerando] = useState(false);
  const [nuevoId, setNuevoId] = useState(null);
  const [copiado, setCopiado] = useState(null);
  const [anulando, setAnulando] = useState(null);

  const cargar = useCallback(async () => {
    try {
      setCodigos(await fetchMisCodigos());
    } catch (error) {
      toast?.error(error.message || "No se pudieron cargar los códigos.");
      setCodigos([]);
    }
  }, [toast]);

  useEffect(() => { cargar(); }, [cargar]);

  async function generar() {
    if (generando) return;
    setGenerando(true);
    try {
      const c = await generarCodigo();
      setNuevoId(c.id);
      await cargar();
    } catch (error) {
      toast?.error(error.message || "No se pudo generar el código.");
    } finally {
      setGenerando(false);
    }
  }

  async function copiar(c) {
    try {
      await navigator.clipboard.writeText(c.codigo);
      setCopiado(c.id);
      setTimeout(() => setCopiado((v) => (v === c.id ? null : v)), 1800);
    } catch {
      toast?.error("No se pudo copiar. Dictalo o mandalo por WhatsApp.");
    }
  }

  async function anular(c) {
    if (anulando) return;
    setAnulando(c.id);
    try {
      await anularCodigo(c.id);
      toast?.success(`Código ${separado(c.codigo)} anulado.`);
      await cargar();
    } catch (error) {
      toast?.error(error.message || "No se pudo anular.");
      await cargar();
    } finally {
      setAnulando(null);
    }
  }

  const activos = (codigos ?? []).filter((c) => c.estado === "activo");
  const usados = (codigos ?? []).filter((c) => c.estado !== "activo").slice(0, 8);

  return (
    <section className="nfc-card cod-tec" style={{ border: "1px solid var(--border)", background: "var(--panel-solid, var(--panel))", borderRadius: 14, padding: "13px 15px", display: "grid", gap: 12 }}>
      <style>{`
        .cod-tec .cod-fila{display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding:9px 11px;border-radius:10px;border:1px solid var(--border)}
        .cod-tec .cod-fila.nuevo{border-color:var(--violet-border);background:var(--violet-soft)}
        .cod-tec .cod-num{font-family:var(--mono, ui-monospace, monospace);font-size:22px;font-weight:700;letter-spacing:.12em;color:var(--text)}
        .cod-tec .cod-gira{animation:cod-gira .8s linear infinite}
        @keyframes cod-gira{to{transform:rotate(360deg)}}
        @media(prefers-reduced-motion:reduce){.cod-tec .cod-gira{animation:none}}
      `}</style>
      <div style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
        <span style={{ width: 32, height: 32, display: "grid", placeItems: "center", borderRadius: 9, background: "var(--violet-soft)", color: "var(--violet)" }}><Ticket size={16} /></span>
        <div style={{ flex: 1, minWidth: 180 }}>
          <div style={{ fontSize: 13.5, fontWeight: 700 }}>Códigos para el pañol</div>
          <div style={{ color: "var(--dim)", fontSize: 11.5, marginTop: 2, lineHeight: 1.45 }}>
            Pasale un código al pañol en vez de tu PIN. El pañolero toca tu nombre y lo escribe donde va el PIN. Sirve una sola vez y vence a las 24 horas.
          </div>
        </div>
        <button type="button" className="ui-btn ui-btn-primario" onClick={generar} disabled={generando}>
          {generando ? <Loader2 size={15} className="cod-gira" /> : <Plus size={15} />} Generar código
        </button>
      </div>

      {codigos === null ? (
        <div style={{ display: "flex", alignItems: "center", gap: 7, fontSize: 12.5, color: "var(--dim)" }}>
          <Loader2 size={14} className="cod-gira" /> Cargando…
        </div>
      ) : (
        <>
          {activos.length ? (
            <div style={{ display: "grid", gap: 6 }}>
              {activos.map((c) => (
                <div key={c.id} className={`cod-fila${c.id === nuevoId ? " nuevo" : ""}`}>
                  <span className="cod-num">{separado(c.codigo)}</span>
                  <span style={{ flex: 1, minWidth: 120, fontSize: 11.5, color: "var(--dim)" }}>Sin usar · vence {hora(c.vence_at)}</span>
                  <button type="button" className="ui-btn" onClick={() => copiar(c)}>
                    {copiado === c.id ? <Check size={14} /> : <Copy size={14} />} {copiado === c.id ? "Copiado" : "Copiar"}
                  </button>
                  <a
                    className="ui-btn"
                    href={`https://wa.me/?text=${encodeURIComponent(`Código para el pañol: ${c.codigo}`)}`}
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    <MessageCircle size={14} /> WhatsApp
                  </a>
                  <button type="button" className="ui-btn ui-btn-fantasma" onClick={() => anular(c)} disabled={anulando === c.id} aria-label={`Anular el código ${c.codigo}`}>
                    {anulando === c.id ? <Loader2 size={14} className="cod-gira" /> : <X size={14} />} Anular
                  </button>
                </div>
              ))}
            </div>
          ) : (
            <div style={{ fontSize: 12.5, color: "var(--dim)" }}>No tenés códigos sin usar.</div>
          )}

          {usados.length ? (
            <div style={{ display: "grid", gap: 4 }}>
              <div style={{ fontSize: 11, fontWeight: 700, color: "var(--dim)", textTransform: "uppercase", letterSpacing: ".06em" }}>Últimos 7 días</div>
              {usados.map((c) => (
                <div key={c.id} style={{ display: "flex", gap: 10, fontSize: 12, color: c.estado === "usado" ? "var(--text)" : "var(--dim)", flexWrap: "wrap" }}>
                  <span style={{ minWidth: 92, color: "var(--dim)" }}>{hora(c.usado_at || c.anulado_at || c.vence_at)}</span>
                  <span>{textoUso(c)}</span>
                </div>
              ))}
            </div>
          ) : null}
        </>
      )}
    </section>
  );
}
