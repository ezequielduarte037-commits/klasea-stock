// "Vuelve al pañol": lo único que se pregunta primero es CÓMO vuelve.
//
//   · Sano (sobró, no se usó, no era lo pedido) → entra al stock en el acto.
//   · Fallado (vino defectuoso, se rompió)      → queda apartado, la obra lo
//     sigue necesitando y Compras decide.
//
// Antes había un solo camino y arrancaba en "defectuoso": lo que sobraba
// terminaba fuera del stock y en la bandeja de Compras. Acá no hay valor por
// defecto: hasta que no se elige el camino, el botón no hace nada.
//
// Se usa desde el panel de devoluciones, el historial de movimientos y el
// kardex del producto. Fuera del panel va por portal, con sus propios estilos.
import { useEffect, useMemo, useState } from "react";
import { createPortal } from "react-dom";
import { AlertTriangle, Minus, PackageCheck, Plus } from "lucide-react";
import { useToast } from "@/components/ui/Toast";
import { CSS_MOSTRADOR } from "@/features/consumibles/mostrador/mostradorEstilos";
import { CSS_PANOL } from "@/features/panol/mostrador/estilosPanol";
import { Hoja } from "@/features/panol/mostrador/CapasPanol";
import {
  SEDES_PANOL, canonicalPanolSede, devolverAlStock, fetchDevueltoDeSalida, registrarDevolucion,
} from "@/features/panol/panolApi";
import { fmtDate, rowMovementAt } from "@/features/panol/panolMovimientos";
import { cantidadDevolvible, fmtCant, unidadCorta } from "./devolucionesLogica";
import { CSS_DEVOLUCIONES } from "./estilosDevoluciones";

const RESPONSABLES = [
  ["proveedor", "Vino fallado de fábrica"],
  ["nosotros", "Se rompió acá"],
  ["sin_definir", "No se sabe todavía"],
];
// El motivo sale de la respuesta anterior: preguntar las dos cosas por separado
// daba combinaciones sin sentido ("llegó roto" + "lo rompimos nosotros").
const MOTIVO_DE_RESPONSABLE = { proveedor: "defectuoso", nosotros: "roto", sin_definir: "otro" };
const NECESITA = [
  ["devuelto", "Que decida Compras"],
  ["esperando_reposicion", "Reponerlo"],
  ["en_reparacion", "Mandarlo a arreglar"],
];
const MOTIVOS_SANO = [
  ["sobrante", "Sobró / no se usó"],
  ["no_corresponde", "No era lo que se pidió"],
];

/** Envuelve una capa del mostrador para usarla fuera del mostrador. */
function CapaSuelta({ children }) {
  return createPortal(
    <div className="dvl-portal">
      <div className="mst mpn dvl">
        <style>{CSS_MOSTRADOR}</style>
        <style>{CSS_PANOL}</style>
        <style>{CSS_DEVOLUCIONES}</style>
        {children}
      </div>
    </div>,
    document.body,
  );
}

function Opciones({ valor, onCambio, opciones, tono = "" }) {
  return (
    <div className="mst-opciones">
      {opciones.map(([clave, label]) => (
        <button
          key={clave}
          type="button"
          className={`mst-opcion${valor === clave ? ` is-elegida${tono ? ` is-${tono}` : ""}` : ""}`}
          aria-pressed={valor === clave}
          onClick={() => onCambio(clave)}
        >
          {label}
        </button>
      ))}
    </div>
  );
}

function leerCantidad(texto) {
  const n = Number(String(texto ?? "").replace(",", "."));
  return Number.isFinite(n) ? n : NaN;
}

/**
 * salida: renglón del egreso (panol_obra_materiales_snapshot).
 * destino: obra o destino al que había ido ("52-25").
 * yaVolvio: lo que ya volvió de esa salida; si no se pasa, se consulta.
 */
export default function HojaDevolver({ salida, destino = "", sedeInicial = null, yaVolvio: yaVolvioDado, enPortal = true, onCerrar, onListo }) {
  const toast = useToast();
  const [yaVolvio, setYaVolvio] = useState(yaVolvioDado ?? null);
  const [camino, setCamino] = useState(null);
  // null = no la tocó: vale todo lo que puede volver (lo normal es que vuelva entero).
  const [cantidadEscrita, setCantidadEscrita] = useState(null);
  const [motivo, setMotivo] = useState("sobrante");
  const [sede, setSede] = useState(() => canonicalPanolSede(salida?.stock_sede) || canonicalPanolSede(sedeInicial) || "");
  const [responsable, setResponsable] = useState("sin_definir");
  const [necesita, setNecesita] = useState("devuelto");
  const [detalle, setDetalle] = useState("");
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (yaVolvioDado != null) return undefined;
    let vivo = true;
    fetchDevueltoDeSalida(salida.id)
      .then((v) => { if (vivo) setYaVolvio(v); })
      .catch(() => { if (vivo) setYaVolvio(0); });
    return () => { vivo = false; };
  }, [salida.id, yaVolvioDado]);

  const cuenta = useMemo(() => cantidadDevolvible(salida, yaVolvio || 0), [salida, yaVolvio]);
  const cargando = yaVolvio == null;
  const cantidad = cantidadEscrita ?? (cargando ? "" : fmtCant(cuenta.disponible));

  const u = unidadCorta(salida.unidad);
  const cant = leerCantidad(cantidad);
  const cantidadMal = !(cant > 0) || cant > cuenta.disponible + 0.0005;
  const listo = !!camino && !cantidadMal && !guardando && !cargando && (camino !== "sano" || !!sede);

  function paso(delta) {
    const actual = Number.isFinite(cant) ? cant : 0;
    const nuevo = Math.min(cuenta.disponible, Math.max(1, Math.round(actual + delta)));
    setCantidadEscrita(fmtCant(nuevo));
  }

  async function confirmar() {
    if (!listo) return;
    setGuardando(true);
    setError("");
    try {
      if (camino === "sano") {
        await devolverAlStock({ snapshotId: salida.id, cantidad: cant, motivo, detalle: detalle.trim() || null, sede });
        toast?.success?.(`${fmtCant(cant)} ${u} de vuelta en el stock de ${sede}.`);
      } else {
        await registrarDevolucion({
          snapshotId: salida.id,
          cantidad: cant,
          motivo: MOTIVO_DE_RESPONSABLE[responsable],
          detalle: detalle.trim() || null,
          necesita,
          responsable,
        });
        toast?.success?.("Quedó apartado. Compras fue avisado.");
      }
      onListo?.({ camino, cantidad: cant, sede });
      onCerrar?.();
    } catch (e) {
      setError(e?.message || "No se pudo registrar.");
    } finally {
      setGuardando(false);
    }
  }

  const sub = [
    `Salieron ${fmtCant(cuenta.salio)} ${u}${destino ? ` para ${destino}` : ""}`,
    salida.retirado_por ? `retiró ${salida.retirado_por}` : "",
    fmtDate(rowMovementAt(salida)),
  ].filter(Boolean).join(" · ");

  const textoBoton = guardando
    ? "Registrando…"
    : !camino
      ? "Elegí cómo vuelve"
      : cantidadMal
        ? `Puede volver hasta ${fmtCant(cuenta.disponible)} ${u}`
        : camino === "sano"
          ? (sede ? `Volver ${fmtCant(cant)} ${u} al stock de ${sede}` : "Elegí a qué pañol vuelve")
          : "Apartar y avisar a Compras";

  const hoja = (
    <Hoja
      titulo={salida.descripcion || "Vuelve al pañol"}
      sub={sub}
      chica={false}
      onCerrar={guardando ? () => {} : onCerrar}
      pie={cuenta.disponible > 0 || cargando ? (
        <button
          type="button"
          className={`mst-btn-grande${camino === "falla" ? " is-falla" : " is-devolucion"}`}
          disabled={!listo}
          onClick={confirmar}
        >
          {textoBoton}
        </button>
      ) : null}
    >
      {!cargando && cuenta.disponible <= 0 ? (
        <div className="mst-aviso">
          <AlertTriangle size={16} aria-hidden="true" />
          <span>De esta salida ya volvió todo ({fmtCant(cuenta.yaVolvio)} {u}). Si volvió algo más, buscá la otra salida.</span>
        </div>
      ) : (
        <>
          <div className="mst-bloque">
            <span className="mst-bloque-titulo">¿Cómo vuelve?</span>
            <div className="dvl-caminos">
              <button type="button" className={`dvl-camino is-sano${camino === "sano" ? " is-elegido" : ""}`} aria-pressed={camino === "sano"} onClick={() => setCamino("sano")}>
                <span className="dvl-camino-icono"><PackageCheck size={19} aria-hidden="true" /></span>
                <strong>Sano: sobró o no se usó</strong>
                <span>Entra al stock del pañol, libre para otra obra.</span>
              </button>
              <button type="button" className={`dvl-camino is-falla${camino === "falla" ? " is-elegido" : ""}`} aria-pressed={camino === "falla"} onClick={() => setCamino("falla")}>
                <span className="dvl-camino-icono"><AlertTriangle size={19} aria-hidden="true" /></span>
                <strong>Fallado o roto</strong>
                <span>Queda apartado. Compras decide si se repara o se repone.</span>
              </button>
            </div>
          </div>

          <div className="mst-bloque">
            <span className="mst-bloque-titulo">Cantidad</span>
            <div className="dvl-fila-cant">
              <div className="mst-cant">
                <button type="button" className="mst-paso" onClick={() => paso(-1)} aria-label="Uno menos"><Minus size={16} /></button>
                <input
                  className="mst-cant-valor"
                  value={cantidad}
                  inputMode="decimal"
                  aria-label="Cantidad que vuelve"
                  onChange={(e) => setCantidadEscrita(e.target.value)}
                />
                <button type="button" className="mst-paso" onClick={() => paso(1)} aria-label="Uno más"><Plus size={16} /></button>
              </div>
              <span className="dvl-de">
                de <span className="mst-num">{fmtCant(cuenta.salio)}</span> {u} que salieron
                {cuenta.yaVolvio > 0 ? <> · ya volvieron <span className="mst-num">{fmtCant(cuenta.yaVolvio)}</span></> : null}
              </span>
            </div>
          </div>

          {camino === "sano" ? (
            <>
              <div className="mst-bloque">
                <span className="mst-bloque-titulo">¿Por qué vuelve?</span>
                <Opciones valor={motivo} onCambio={setMotivo} opciones={MOTIVOS_SANO} tono="teal" />
              </div>
              <div className="mst-bloque">
                <span className="mst-bloque-titulo">¿A qué pañol?</span>
                <Opciones valor={sede} onCambio={setSede} opciones={SEDES_PANOL.map((s) => [s, s])} tono="teal" />
              </div>
              <div className="dvl-nota is-teal">Queda libre en el stock: la obra no lo reclama y a Compras no le llega nada.</div>
            </>
          ) : null}

          {camino === "falla" ? (
            <>
              <div className="mst-bloque">
                <span className="mst-bloque-titulo">¿De quién es la falla?</span>
                <Opciones valor={responsable} onCambio={setResponsable} opciones={RESPONSABLES} tono="rojo" />
                <div className="dvl-nota">
                  {responsable === "proveedor"
                    ? "Se le puede reclamar al proveedor."
                    : responsable === "nosotros"
                      ? "Se registra como pérdida nuestra: no se le reclama a nadie."
                      : "Compras lo define después. Mientras tanto no entra en el reclamo."}
                </div>
              </div>
              <div className="mst-bloque">
                <span className="mst-bloque-titulo">¿Qué hace falta?</span>
                <Opciones valor={necesita} onCambio={setNecesita} opciones={NECESITA} tono="rojo" />
              </div>
            </>
          ) : null}

          {camino ? (
            <label className="mst-bloque">
              <span className="mst-bloque-titulo">{camino === "falla" ? "Qué tiene" : "Observación"}</span>
              <input className="ui-input dvl-campo" value={detalle} onChange={(e) => setDetalle(e.target.value)} onKeyDown={(e) => { if (e.key === "Enter") confirmar(); }} />
            </label>
          ) : null}

          {error ? <div className="mst-error">{error}</div> : null}
        </>
      )}
    </Hoja>
  );

  return enPortal ? <CapaSuelta>{hoja}</CapaSuelta> : hoja;
}
