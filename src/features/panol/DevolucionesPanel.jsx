// Devoluciones del pañol, con el dibujo del mostrador.
//
// Izquierda: lo que salió y puede volver. Se busca por producto, código, obra o
// quién lo retiró (sin texto, lo de los últimos 15 días) y se toca para
// registrar la vuelta. La primera pregunta es CÓMO vuelve:
//   · Sano (sobró, no se usó)  → al stock en el acto. Nada que decidir.
//   · Fallado o roto           → apartado; Compras decide reparar o reponer.
//
// Derecha: el seguimiento. "En reclamo" son las falladas abiertas, en las
// tres preguntas de siempre (para decidir / en reparación / esperando
// reposición). "Volvieron al stock" es lo que entró sano en el último mes.
//
// Hasta el 09/12/2026 había un solo camino (el de la falla) y lo que sobraba
// quedaba fuera del stock, con la obra "reclamando" y Compras con un aviso de
// prioridad alta. Las que quedaron así se marcan "Parece sobrante" y desde su
// ficha se pasan al stock.
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  AlertTriangle, Building2, Clock, Factory, PackageCheck, RotateCcw, ScanBarcode, Send, Undo2, Wrench, X,
} from "lucide-react";
import Cargando from "@/components/ui/Cargando";
import { useToast } from "@/components/ui/Toast";
import { CSS_MOSTRADOR } from "@/features/consumibles/mostrador/mostradorEstilos";
import { CSS_PANOL } from "@/features/panol/mostrador/estilosPanol";
import { Hoja } from "@/features/panol/mostrador/CapasPanol";
import {
  DESTINO_TIPO_META,
  DEVOLUCION_DESTINO_TIPO,
  DEVOLUCION_ESTADOS,
  DEVOLUCION_MOTIVO_LABEL,
  RESPONSABLE_META,
  SEDES_PANOL,
  agregarNotaDevolucion,
  canonicalPanolSede,
  devolucionEntraAlStock,
  fetchDevolucionNotas,
  fetchDevoluciones,
  resolverDevolucion,
} from "@/features/panol/panolApi";
import { fmtDate } from "@/features/panol/panolMovimientos";
import HojaDevolver from "@/features/panol/devoluciones/HojaDevolver";
import {
  esAbierta, fmtCant, ordenarSeguimiento, pareceSobrante, salidasParaDevolver, unidadCorta,
} from "@/features/panol/devoluciones/devolucionesLogica";
import { CSS_DEVOLUCIONES } from "@/features/panol/devoluciones/estilosDevoluciones";

const DIAS_RECIENTES = 15;
const UMBRAL_VIEJO = 15;      // días afuera sin volver
const UMBRAL_QUIETO = 7;      // días sin que nadie la toque

const GRUPOS = [
  { estado: "devuelto", titulo: "Para decidir", clase: "is-decidir", vacio: "Nada esperando decisión." },
  { estado: "en_reparacion", titulo: "En reparación", clase: "is-reparacion", vacio: "Nada en el taller." },
  { estado: "esperando_reposicion", titulo: "Esperando reposición", clase: "is-reposicion", vacio: "Nada esperando reemplazo." },
];

// Lo que se puede hacer desde cada estado. "Era sobrante" está en todos: las
// cargadas por el camino viejo pueden estar en cualquiera.
const ACCIONES = {
  devuelto: [
    ["en_reparacion", "Mandar a reparar"],
    ["esperando_reposicion", "Reclamar reposición"],
    ["descartado", "Descartar"],
  ],
  en_reparacion: [
    ["reparado", "Volvió reparado"],
    ["esperando_reposicion", "No tiene arreglo: reponer"],
    ["descartado", "No tuvo arreglo"],
  ],
  esperando_reposicion: [
    ["repuesto", "Llegó el reemplazo"],
    ["nota_credito", "Nota de crédito"],
    ["rechazado", "El proveedor no se hizo cargo"],
  ],
};

// Mandar a reparar o reclamar sacan el material: hay que saber a dónde y por
// cuenta de quién, si no en tres semanas nadie se acuerda.
const PIDE_DESTINO = {
  en_reparacion: { titulo: "Mandar a reparar", pregunta: "¿Quién lo arregla?", tipos: DEVOLUCION_DESTINO_TIPO },
  esperando_reposicion: {
    titulo: "Reclamar reposición",
    pregunta: "¿A quién se le reclama?",
    tipos: [["proveedor", "Al proveedor que lo vendió"], ["taller", "A otro proveedor"]],
  },
};

const CIERRES_SIMPLES = {
  descartado: { titulo: "Descartar", texto: "Se da por perdido. La obra lo sigue necesitando: hay que reponerlo por otro lado." },
  nota_credito: { titulo: "Nota de crédito", texto: "El proveedor devuelve la plata, no el material. La obra lo sigue necesitando." },
  rechazado: { titulo: "El proveedor no se hizo cargo", texto: "Se cierra sin reposición. La obra lo sigue necesitando." },
};

function fmtMoneda(valor, moneda) {
  const n = Number(valor || 0);
  if (!n) return "";
  const texto = n.toLocaleString("es-AR", { maximumFractionDigits: 0 });
  return moneda === "USD" ? `USD ${texto}` : `$${texto}`;
}

function fmtDia(iso) {
  if (!iso) return "";
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? "" : d.toLocaleDateString("es-AR", { day: "2-digit", month: "2-digit" });
}

function dias(fila) {
  return fila.dias_afuera ?? fila.dias_desde_devolucion ?? 0;
}

function textoDias(fila) {
  const d = dias(fila);
  const cuantos = d === 0 ? "hoy" : `hace ${d} ${d === 1 ? "día" : "días"}`;
  if (fila.dias_afuera != null) return d === 0 ? "salió hoy" : `afuera ${cuantos}`;
  return d === 0 ? "volvió hoy" : `volvió ${cuantos}`;
}

// Las notas automáticas de la base dicen "Pasa a en_reparacion · Baron".
function notaLegible(texto) {
  return String(texto || "").replace(/Pasa a ([a-z_]+)/g, (todo, clave) => (
    DEVOLUCION_ESTADOS[clave] ? `Pasa a «${DEVOLUCION_ESTADOS[clave].label}»` : todo
  ));
}

function responsableDe(fila) {
  return RESPONSABLE_META[fila.responsable] ? fila.responsable : "sin_definir";
}

function useAncho(ref) {
  const [ancho, setAncho] = useState(1200);
  useEffect(() => {
    const nodo = ref.current;
    if (!nodo || typeof ResizeObserver === "undefined") return undefined;
    const obs = new ResizeObserver(([entrada]) => setAncho(entrada.contentRect.width));
    obs.observe(nodo);
    return () => obs.disconnect();
  }, [ref]);
  return ancho;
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

/* ── Fila de una salida (lo que puede volver) ─────────────────────────────── */
function FilaSalida({ salida, onElegir }) {
  const { row } = salida;
  const u = unidadCorta(row.unidad);
  const inicial = String(row.descripcion || "?").trim().charAt(0).toUpperCase();
  const sub = [
    salida.destino || "sin obra",
    row.retirado_por ? `retiró ${row.retirado_por}` : "",
    fmtDate(salida.fecha),
  ].filter(Boolean).join(" · ");
  return (
    <button type="button" className="mst-res dvl-res" onClick={() => onElegir(salida)}>
      <span className="mst-res-foto">
        {row.imagen_url ? <img src={row.imagen_url} alt="" loading="lazy" /> : <span className="mst-inicial">{inicial}</span>}
      </span>
      <span className="mst-res-texto">
        <span className="mst-res-nombre" style={{ display: "block" }}>{row.descripcion}</span>
        <span className="mst-res-sub" style={{ display: "block" }}>{sub}</span>
      </span>
      <span className="mst-res-fin">
        <span className="dvl-res-cant">
          {fmtCant(salida.disponible)} {u}
          {salida.yaVolvio > 0 ? <small> de {fmtCant(salida.salio)}</small> : null}
        </span>
        <span className="dvl-res-ir"><Undo2 size={14} aria-hidden="true" /> Vuelve</span>
      </span>
    </button>
  );
}

/* ── Tarjetas del seguimiento ─────────────────────────────────────────────── */
function ItemReclamo({ fila, onAbrir }) {
  const viejo = dias(fila) >= UMBRAL_VIEJO;
  const quieto = Number(fila.dias_sin_movimiento ?? 0) >= UMBRAL_QUIETO;
  const resp = responsableDe(fila);
  return (
    <button type="button" className={`dvl-item${viejo ? " is-viejo" : ""}`} onClick={onAbrir}>
      <span className="dvl-item-fila">
        <span className="dvl-item-nombre">{fila.descripcion}</span>
        <span className="dvl-item-cant">{fmtCant(fila.cantidad)} {unidadCorta(fila.unidad)}</span>
      </span>
      <span className="dvl-item-sub">
        {fila.obra_codigo ? <span>{fila.obra_codigo}</span> : null}
        <span className={viejo ? "is-rojo" : undefined}>{textoDias(fila)}</span>
        {fila.destino ? <span>{fila.destino}</span> : null}
        <span>{resp === "proveedor" ? "del proveedor" : resp === "nosotros" ? "rotura nuestra" : "culpa sin definir"}</span>
        {quieto ? <span className="is-rojo">sin movimiento</span> : null}
      </span>
      {pareceSobrante(fila) ? <span className="dvl-pista"><PackageCheck size={12} aria-hidden="true" /> Parece sobrante</span> : null}
      {fila.ultima_nota ? <span className="dvl-item-nota">{notaLegible(fila.ultima_nota)}</span> : fila.detalle ? <span className="dvl-item-nota">{fila.detalle}</span> : null}
    </button>
  );
}

function ItemAlStock({ fila, onAbrir }) {
  const motivo = fila.estado === "a_stock"
    ? (DEVOLUCION_MOTIVO_LABEL[fila.motivo] || "Sobró")
    : (DEVOLUCION_ESTADOS[fila.estado]?.label || fila.estado);
  return (
    <button type="button" className="dvl-item" onClick={onAbrir}>
      <span className="dvl-item-fila">
        <span className="dvl-item-nombre">{fila.descripcion}</span>
        <span className="dvl-item-cant" style={{ color: "var(--teal)" }}>+{fmtCant(fila.cantidad)} {unidadCorta(fila.unidad)}</span>
      </span>
      <span className="dvl-item-sub">
        {fila.obra_codigo ? <span>de {fila.obra_codigo}</span> : null}
        {fila.stock_sede ? <span>a {fila.stock_sede}</span> : null}
        <span>{motivo}</span>
        <span>{fmtDia(fila.cerrado_at || fila.devuelto_at)}</span>
        {fila.decidido_por_nombre || fila.registrado_por_nombre ? <span>{fila.decidido_por_nombre || fila.registrado_por_nombre}</span> : null}
      </span>
      {fila.detalle ? <span className="dvl-item-nota">{fila.detalle}</span> : null}
    </button>
  );
}

/* ── Ficha ────────────────────────────────────────────────────────────────── */
function Ficha({ fila, verPrecios, onAccion, onCambio, onCerrar }) {
  const toast = useToast();
  const [notas, setNotas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [texto, setTexto] = useState("");
  const [enviando, setEnviando] = useState(false);

  const cargar = useCallback(async () => {
    setCargando(true);
    try {
      setNotas(await fetchDevolucionNotas(fila.id));
    } catch {
      setNotas([]);
    } finally {
      setCargando(false);
    }
  }, [fila.id]);

  useEffect(() => { cargar(); }, [cargar]);

  async function anotar() {
    const limpio = texto.trim();
    if (!limpio || enviando) return;
    setEnviando(true);
    try {
      await agregarNotaDevolucion(fila.id, limpio);
      setTexto("");
      await cargar();
      onCambio?.();
    } catch (error) {
      toast?.error?.(error.message || "No se pudo guardar la nota.");
    } finally {
      setEnviando(false);
    }
  }

  const abierta = esAbierta(fila);
  const resp = responsableDe(fila);
  const u = unidadCorta(fila.unidad);
  const acciones = abierta ? (ACCIONES[fila.estado] ?? []) : [];
  const sobrante = pareceSobrante(fila);
  const meta = DESTINO_TIPO_META[fila.destino_tipo];

  const datos = [
    ["Cantidad", `${fmtCant(fila.cantidad)} ${u}`],
    ["Obra", fila.obra_codigo || "—"],
    ["Lo había retirado", fila.retirado_por || "—"],
    ["Motivo", DEVOLUCION_MOTIVO_LABEL[fila.motivo] || fila.motivo || "—"],
    ["Código", fila.material_codigo || "—"],
    fila.stock_sede ? ["Volvió al stock de", fila.stock_sede] : ["Proveedor", fila.proveedor_nombre || fila.destino || "—"],
    verPrecios ? ["Valor del material", fmtMoneda(fila.valor_estimado, fila.moneda) || "sin precio"] : null,
    verPrecios && fila.costo_reparacion ? ["Costo de reparación", fmtMoneda(fila.costo_reparacion, fila.moneda)] : null,
  ].filter(Boolean);

  const hitos = [
    ["Volvió al pañol", fila.devuelto_at, fila.registrado_por_nombre],
    ["Se decidió qué hacer", fila.decidido_at && fila.decidido_at !== fila.cerrado_at ? fila.decidido_at : null, fila.decidido_por_nombre],
    ["Salió del pañol", fila.salida_at, fila.destino],
    ["Cerrada", fila.cerrado_at, DEVOLUCION_ESTADOS[fila.estado]?.label],
  ].filter(([, cuando]) => !!cuando);

  return (
    <Hoja
      titulo={fila.descripcion}
      sub={`${fmtCant(fila.cantidad)} ${u} · ${DEVOLUCION_ESTADOS[fila.estado]?.label || fila.estado}${fila.obra_codigo ? ` · ${fila.obra_codigo}` : ""}`}
      chica={false}
      onCerrar={onCerrar}
    >
      <div className="dvl-chips">
        {fila.estado === "a_stock" || fila.stock_snapshot_id ? (
          <span className="dvl-chip is-teal"><PackageCheck size={12} aria-hidden="true" /> En el stock{fila.stock_sede ? ` de ${fila.stock_sede}` : ""}</span>
        ) : resp === "proveedor" ? (
          <span className="dvl-chip is-cian"><Factory size={12} aria-hidden="true" /> Del proveedor</span>
        ) : resp === "nosotros" ? (
          <span className="dvl-chip is-rojo"><AlertTriangle size={12} aria-hidden="true" /> Rotura nuestra</span>
        ) : (
          <span className="dvl-chip">Culpa sin definir</span>
        )}
        {fila.destino || meta ? (
          <span className={`dvl-chip ${fila.destino_tipo === "interno" ? "is-verde" : "is-violeta"}`} title={meta?.ayuda}>
            {fila.destino_tipo === "interno" ? <Wrench size={12} aria-hidden="true" /> : <Building2 size={12} aria-hidden="true" />}
            {fila.destino || meta?.label}
          </span>
        ) : null}
        {abierta ? <span className="dvl-chip"><Clock size={12} aria-hidden="true" /> {textoDias(fila)}</span> : null}
      </div>

      {fila.detalle ? <div className="dvl-cita">“{fila.detalle}”</div> : null}

      {abierta ? (
        <div className="mst-bloque">
          <span className="mst-bloque-titulo">Qué se hace</span>
          <div className="dvl-acciones">
            {sobrante ? (
              <button type="button" className="dvl-accion is-teal" onClick={() => onAccion(fila, "a_stock")}>
                <PackageCheck size={15} aria-hidden="true" /> Era sobrante: al stock
              </button>
            ) : null}
            {acciones.map(([estado, label]) => (
              <button key={estado} type="button" className="dvl-accion" onClick={() => onAccion(fila, estado)}>{label}</button>
            ))}
            {!sobrante ? (
              <button type="button" className="dvl-accion is-apagada" onClick={() => onAccion(fila, "a_stock")}>
                En realidad estaba sano: al stock
              </button>
            ) : null}
          </div>
        </div>
      ) : null}

      <div className="dvl-datos">
        {datos.map(([label, valor]) => (
          <div key={label} className="dvl-dato"><span>{label}</span><b>{valor}</b></div>
        ))}
      </div>

      {hitos.length ? (
        <div className="mst-bloque">
          <span className="mst-bloque-titulo">Recorrido</span>
          {hitos.map(([label, cuando, quien]) => (
            <div key={label} className="dvl-hito">
              <i />
              <b style={{ fontWeight: 600 }}>{label}</b>
              <span className="mst-num">{fmtDate(cuando)}</span>
              {quien ? <span>· {quien}</span> : null}
            </div>
          ))}
        </div>
      ) : null}

      <div className="mst-bloque">
        <span className="mst-bloque-titulo">Seguimiento</span>
        <div className="dvl-anotar">
          <input
            className="ui-input"
            value={texto}
            aria-label="Anotación"
            onChange={(e) => setTexto(e.target.value)}
            onKeyDown={(e) => { if (e.key === "Enter") anotar(); }}
          />
          <button type="button" className="ui-btn" onClick={anotar} disabled={!texto.trim() || enviando}>
            <Send size={14} aria-hidden="true" /> Anotar
          </button>
        </div>
        {cargando ? (
          <Cargando compacto texto="Cargando el seguimiento…" />
        ) : notas.length ? (
          <div className="dvl-notas">
            {notas.map((nota) => (
              <div key={nota.id} className="dvl-nota-item">
                {notaLegible(nota.texto)}
                <small>
                  {fmtDate(nota.created_at)}
                  {nota.autor_nombre ? ` · ${nota.autor_nombre}` : ""}
                  {nota.estado_en_ese_momento ? ` · ${DEVOLUCION_ESTADOS[nota.estado_en_ese_momento]?.label || nota.estado_en_ese_momento}` : ""}
                </small>
              </div>
            ))}
          </div>
        ) : (
          <div className="dvl-nota">Sin anotaciones. Cada llamada que anotes acá es una llamada que nadie repite.</div>
        )}
      </div>
    </Hoja>
  );
}

/* ── Hojas de acción ──────────────────────────────────────────────────────── */

// A dónde va: taller, proveedor o acá. Mismo formulario de siempre.
function HojaDestino({ fila, estado, verPrecios, ocupado, onConfirmar, onCerrar }) {
  const config = PIDE_DESTINO[estado];
  const [tipo, setTipo] = useState(fila.destino_tipo && config.tipos.some(([k]) => k === fila.destino_tipo) ? fila.destino_tipo : "proveedor");
  const [destino, setDestino] = useState(fila.destino || fila.proveedor_nombre || "");
  const [responsable, setResponsable] = useState(responsableDe(fila));
  const [costo, setCosto] = useState(fila.costo_reparacion != null ? String(fila.costo_reparacion) : "");
  const [nota, setNota] = useState("");
  const meta = DESTINO_TIPO_META[tipo];
  const listo = !!destino.trim() && !ocupado;

  return (
    <Hoja
      titulo={config.titulo}
      sub={`${fmtCant(fila.cantidad)} ${unidadCorta(fila.unidad)} · ${fila.descripcion}`}
      onCerrar={onCerrar}
      pie={(
        <button type="button" className="mst-btn-grande" disabled={!listo} onClick={() => onConfirmar({
          destino: destino.trim(), destinoTipo: tipo, responsable, costoReparacion: costo, notas: nota.trim() || null,
        })}>
          {ocupado ? "Guardando…" : destino.trim() ? "Confirmar" : "Falta el nombre"}
        </button>
      )}
    >
      <div className="mst-bloque">
        <span className="mst-bloque-titulo">{config.pregunta}</span>
        <Opciones valor={tipo} onCambio={setTipo} opciones={config.tipos} />
        {meta?.ayuda ? <div className="dvl-nota">{meta.ayuda}</div> : null}
      </div>
      <label className="mst-bloque">
        <span className="mst-bloque-titulo">Nombre</span>
        <input className="ui-input dvl-campo" value={destino} onChange={(e) => setDestino(e.target.value)} />
      </label>
      <div className="mst-bloque">
        <span className="mst-bloque-titulo">¿De quién fue la falla?</span>
        <Opciones valor={responsable} onCambio={setResponsable} opciones={[["proveedor", "Vino fallado"], ["nosotros", "Se rompió acá"], ["sin_definir", "No se sabe"]]} />
      </div>
      {verPrecios && tipo !== "interno" ? (
        <label className="mst-bloque">
          <span className="mst-bloque-titulo">Costo de la reparación</span>
          <input className="ui-input dvl-campo mst-num" inputMode="decimal" value={costo} onChange={(e) => setCosto(e.target.value)} />
        </label>
      ) : null}
      <label className="mst-bloque">
        <span className="mst-bloque-titulo">Observación</span>
        <input className="ui-input dvl-campo" value={nota} onChange={(e) => setNota(e.target.value)} />
      </label>
    </Hoja>
  );
}

// Vuelve al estante: era sobrante, volvió reparado o llegó el reemplazo.
function HojaAlStock({ fila, estado, sedeInicial, ocupado, onConfirmar, onCerrar }) {
  const esSobrante = estado === "a_stock";
  const [sede, setSede] = useState(() => canonicalPanolSede(fila.stock_sede) || canonicalPanolSede(sedeInicial) || "");
  const [donde, setDonde] = useState(esSobrante ? "libre" : fila.obra_codigo ? "obra" : "libre");
  const [motivo, setMotivo] = useState(fila.motivo === "no_corresponde" ? "no_corresponde" : "sobrante");
  const [nota, setNota] = useState("");
  const pasaPorPanol = donde !== "afuera";
  const listo = !ocupado && (!pasaPorPanol || !!sede);
  const u = unidadCorta(fila.unidad);
  const titulo = esSobrante ? "Era sobrante: al stock" : estado === "reparado" ? "Volvió reparado" : "Llegó el reemplazo";

  const opcionesDonde = [
    ...(fila.obra_codigo ? [["obra", `En el pañol, apartado para ${fila.obra_codigo}`]] : []),
    ["libre", "En el pañol, libre"],
    ["afuera", "No pasa por el pañol"],
  ];

  const texto = ocupado
    ? "Guardando…"
    : !pasaPorPanol
      ? "Cerrar la devolución"
      : !sede
        ? "Elegí a qué pañol vuelve"
        : `Entrar ${fmtCant(fila.cantidad)} ${u} al stock de ${sede}`;

  return (
    <Hoja
      titulo={titulo}
      sub={`${fmtCant(fila.cantidad)} ${u} · ${fila.descripcion}${fila.obra_codigo ? ` · ${fila.obra_codigo}` : ""}`}
      onCerrar={onCerrar}
      pie={(
        <button type="button" className={`mst-btn-grande${pasaPorPanol ? " is-devolucion" : ""}`} disabled={!listo} onClick={() => onConfirmar({
          sede, donde, motivo, notas: nota.trim() || null,
        })}>
          {texto}
        </button>
      )}
    >
      {esSobrante ? (
        <>
          <div className="dvl-nota">
            Entra al stock libre. La obra deja de reclamarlo{fila.aviso_id ? " y el aviso a Compras se da por resuelto" : ""}.
          </div>
          <div className="mst-bloque">
            <span className="mst-bloque-titulo">¿Por qué volvió?</span>
            <Opciones valor={motivo} onCambio={setMotivo} opciones={[["sobrante", "Sobró / no se usó"], ["no_corresponde", "No era lo que se pidió"]]} tono="teal" />
          </div>
        </>
      ) : (
        <div className="mst-bloque">
          <span className="mst-bloque-titulo">¿Dónde queda?</span>
          <Opciones valor={donde} onCambio={setDonde} opciones={opcionesDonde} tono="teal" />
          <div className="dvl-nota">
            {donde === "obra"
              ? `Queda en el pañol reservado para ${fila.obra_codigo}: se retira de nuevo por el mostrador.`
              : donde === "libre"
                ? "Queda en el pañol libre, para cualquier obra."
                : "Se cierra sin tocar el stock (por ejemplo, el reemplazo fue directo al barco)."}
          </div>
        </div>
      )}
      {pasaPorPanol ? (
        <div className="mst-bloque">
          <span className="mst-bloque-titulo">¿A qué pañol?</span>
          <Opciones valor={sede} onCambio={setSede} opciones={SEDES_PANOL.map((s) => [s, s])} tono="teal" />
        </div>
      ) : null}
      <label className="mst-bloque">
        <span className="mst-bloque-titulo">Observación</span>
        <input className="ui-input dvl-campo" value={nota} onChange={(e) => setNota(e.target.value)} />
      </label>
    </Hoja>
  );
}

function HojaCierre({ fila, estado, ocupado, onConfirmar, onCerrar }) {
  const config = CIERRES_SIMPLES[estado];
  const [nota, setNota] = useState("");
  return (
    <Hoja
      titulo={config.titulo}
      sub={`${fmtCant(fila.cantidad)} ${unidadCorta(fila.unidad)} · ${fila.descripcion}`}
      onCerrar={onCerrar}
      pie={(
        <>
          <button type="button" className="ui-btn" onClick={onCerrar}>Volver</button>
          <button type="button" className="ui-btn ui-btn-peligro" disabled={ocupado} onClick={() => onConfirmar({ notas: nota.trim() || null })}>
            {ocupado ? "Guardando…" : config.titulo}
          </button>
        </>
      )}
    >
      <div className="dvl-nota">{config.texto}</div>
      <label className="mst-bloque">
        <span className="mst-bloque-titulo">Observación</span>
        <input className="ui-input dvl-campo" value={nota} onChange={(e) => setNota(e.target.value)} />
      </label>
    </Hoja>
  );
}

/* ── Pantalla ─────────────────────────────────────────────────────────────── */
// rows: el ledger del pañol (para encontrar las salidas). sede: la del usuario.
// onCambio: refresca el stock de la pantalla cuando algo entra al pañol.
// verPrecios: el pañol no ve montos.
export default function DevolucionesPanel({ rows = [], obras = [], sede = null, verPrecios = true, onCambio }) {
  const toast = useToast();
  const raizRef = useRef(null);
  const campoRef = useRef(null);
  const ancho = useAncho(raizRef);
  const angosto = ancho < 820;

  const [devoluciones, setDevoluciones] = useState(null);
  const [errorCarga, setErrorCarga] = useState("");
  const [refrescando, setRefrescando] = useState(false);
  const [texto, setTexto] = useState("");
  const [limite, setLimite] = useState(30);
  const [vista, setVista] = useState("reclamo");
  const [devolver, setDevolver] = useState(null);
  const [fichaId, setFichaId] = useState("");
  const [accion, setAccion] = useState(null);
  const [ocupado, setOcupado] = useState(false);

  const cargar = useCallback(async () => {
    setRefrescando(true);
    try {
      setDevoluciones(await fetchDevoluciones({ soloAbiertas: false }));
      setErrorCarga("");
    } catch (error) {
      setErrorCarga(error.message || "No se pudieron cargar las devoluciones.");
      setDevoluciones((prev) => prev ?? []);
    } finally {
      setRefrescando(false);
    }
  }, []);

  useEffect(() => { cargar(); }, [cargar]);

  function buscar(valor) {
    setTexto(valor);
    setLimite(30);
  }

  const obraById = useMemo(() => new Map((obras || []).map((o) => [o.id, o])), [obras]);

  const { salidas, total } = useMemo(
    () => salidasParaDevolver(rows, { devoluciones: devoluciones ?? [], obraById, texto, dias: DIAS_RECIENTES, limite }),
    [rows, devoluciones, obraById, texto, limite],
  );

  const seg = useMemo(() => ordenarSeguimiento(devoluciones ?? []), [devoluciones]);

  // El reclamo se suma sobre TODO lo abierto: no cambia según lo que se mire.
  const reclamable = useMemo(() => {
    const porMoneda = new Map();
    for (const lista of seg.abiertas.values()) {
      for (const fila of lista) {
        const valor = Number(fila.valor_reclamable || 0);
        if (valor > 0) porMoneda.set(fila.moneda || "ARS", (porMoneda.get(fila.moneda || "ARS") || 0) + valor);
      }
    }
    return [...porMoneda.entries()].map(([moneda, valor]) => fmtMoneda(valor, moneda)).join(" · ");
  }, [seg]);

  const ficha = useMemo(() => (devoluciones ?? []).find((f) => f.id === fichaId) || null, [devoluciones, fichaId]);

  async function despues() {
    await cargar();
    onCambio?.();
  }

  function pedirAccion(fila, estado) {
    setAccion({ fila, estado });
  }

  async function ejecutar(trabajo, mensaje) {
    setOcupado(true);
    try {
      await trabajo();
      toast?.success?.(mensaje);
      setAccion(null);
      setFichaId("");
      await despues();
    } catch (error) {
      toast?.error?.(error.message || "No se pudo actualizar.");
    } finally {
      setOcupado(false);
    }
  }

  let capaAccion = null;
  if (accion) {
    const { fila, estado } = accion;
    const cerrar = () => setAccion(null);
    if (PIDE_DESTINO[estado]) {
      capaAccion = (
        <HojaDestino
          fila={fila} estado={estado} verPrecios={verPrecios} ocupado={ocupado} onCerrar={cerrar}
          onConfirmar={(extra) => ejecutar(() => resolverDevolucion(fila.id, estado, extra), DEVOLUCION_ESTADOS[estado]?.label || "Actualizado.")}
        />
      );
    } else if (estado === "a_stock" || estado === "reparado" || estado === "repuesto") {
      capaAccion = (
        <HojaAlStock
          fila={fila} estado={estado} sedeInicial={sede} ocupado={ocupado} onCerrar={cerrar}
          onConfirmar={({ sede: sedeElegida, donde, motivo, notas }) => ejecutar(
            () => (donde === "afuera"
              ? resolverDevolucion(fila.id, estado, { notas })
              : devolucionEntraAlStock(fila.id, estado, { sede: sedeElegida, paraObra: donde === "obra", notas, motivo })),
            donde === "afuera"
              ? DEVOLUCION_ESTADOS[estado]?.label || "Cerrada."
              : `${fmtCant(fila.cantidad)} ${unidadCorta(fila.unidad)} de vuelta en el stock de ${sedeElegida}.`,
          )}
        />
      );
    } else if (CIERRES_SIMPLES[estado]) {
      capaAccion = (
        <HojaCierre
          fila={fila} estado={estado} ocupado={ocupado} onCerrar={cerrar}
          onConfirmar={({ notas }) => ejecutar(() => resolverDevolucion(fila.id, estado, { notas }), DEVOLUCION_ESTADOS[estado]?.label || "Cerrada.")}
        />
      );
    }
  }

  const cargando = devoluciones == null;

  return (
    <div className="dvl-raiz" ref={raizRef}>
      <div className={`mst mpn dvl${angosto ? " is-angosto" : ""}`}>
        <style>{CSS_MOSTRADOR}</style>
        <style>{CSS_PANOL}</style>
        <style>{CSS_DEVOLUCIONES}</style>

        <div className="mst-barra">
          <div className="mst-lector is-devolucion">
            <ScanBarcode size={20} className="mst-lector-icono" aria-hidden="true" />
            <input
              ref={campoRef}
              value={texto}
              onChange={(e) => buscar(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter" && salidas.length === 1) setDevolver(salidas[0]);
                if (e.key === "Escape") buscar("");
              }}
              placeholder={angosto ? "¿Qué vuelve?" : "¿Qué vuelve al pañol? Producto, código, obra o quién lo retiró"}
              aria-label="Buscar la salida de lo que vuelve"
              autoComplete="off"
              spellCheck={false}
            />
            {texto ? (
              <button type="button" className="mst-lector-limpiar" onClick={() => { buscar(""); campoRef.current?.focus(); }} aria-label="Borrar la búsqueda">
                <X size={15} />
              </button>
            ) : null}
          </div>
          <div className="mst-estados">
            <button type="button" className="mst-icono-btn" onClick={() => { cargar(); onCambio?.(); }} aria-label="Actualizar" title="Actualizar">
              <RotateCcw size={16} className={refrescando ? "mst-gira" : ""} />
            </button>
          </div>
        </div>

        <div className="mst-cuerpo">
          <div className="mst-col mst-col-botonera">
            {errorCarga ? <div className="mst-error">{errorCarga}</div> : null}
            <section>
              <div className="mst-titulo-seccion">
                {texto.trim() ? "Salidas que coinciden" : `Salidas de los últimos ${DIAS_RECIENTES} días`}
                <span className="mst-num">{total}</span>
              </div>
              {cargando ? (
                <Cargando texto="Buscando las salidas…" />
              ) : salidas.length ? (
                <div className="mst-resultados">
                  {salidas.map((salida) => (
                    <FilaSalida key={salida.row.id} salida={salida} onElegir={setDevolver} />
                  ))}
                </div>
              ) : (
                <div className="mst-vacio">
                  {texto.trim()
                    ? "Ninguna salida coincide. Probá con otra palabra, el código o la obra."
                    : `No salió nada en los últimos ${DIAS_RECIENTES} días. Buscá por nombre para ver salidas más viejas.`}
                </div>
              )}
              {total > salidas.length ? (
                <div style={{ display: "grid", marginTop: 8 }}>
                  <button type="button" className="dvl-mas" onClick={() => setLimite((n) => n + 30)}>
                    Ver más ({total - salidas.length})
                  </button>
                </div>
              ) : null}
            </section>
          </div>

          <div className="mst-col mst-col-carrito">
            <div className="dvl-tabs" role="tablist" aria-label="Seguimiento">
              <button type="button" role="tab" aria-selected={vista === "reclamo"} className={`dvl-tab${vista === "reclamo" ? " is-activo" : ""}`} onClick={() => setVista("reclamo")}>
                En reclamo <span className="mst-num">{seg.totalAbiertas}</span>
              </button>
              <button type="button" role="tab" aria-selected={vista === "stock"} className={`dvl-tab is-teal${vista === "stock" ? " is-activo" : ""}`} onClick={() => setVista("stock")}>
                Volvieron al stock <span className="mst-num">{seg.alStock.length}</span>
              </button>
            </div>
            {vista === "reclamo" && verPrecios && reclamable ? (
              <div className="dvl-reclamo">Reclamable al proveedor: <span className="mst-num">{reclamable}</span></div>
            ) : null}

            <div className="dvl-seg">
              {cargando ? (
                <Cargando compacto texto="Cargando devoluciones…" />
              ) : vista === "reclamo" ? (
                GRUPOS.map((grupo) => {
                  const lista = seg.abiertas.get(grupo.estado) ?? [];
                  return (
                    <div key={grupo.estado} className={`dvl-grupo ${grupo.clase}`}>
                      <div className="dvl-grupo-titulo"><i />{grupo.titulo}<span className="mst-num">{lista.length}</span></div>
                      {lista.length
                        ? lista.map((fila) => <ItemReclamo key={fila.id} fila={fila} onAbrir={() => setFichaId(fila.id)} />)
                        : <div className="dvl-grupo-vacio">{grupo.vacio}</div>}
                    </div>
                  );
                })
              ) : (
                <div className="dvl-grupo is-stock">
                  <div className="dvl-grupo-titulo"><i />Último mes<span className="mst-num">{seg.alStock.length}</span></div>
                  {seg.alStock.length
                    ? seg.alStock.map((fila) => <ItemAlStock key={fila.id} fila={fila} onAbrir={() => setFichaId(fila.id)} />)
                    : <div className="dvl-grupo-vacio">Nada volvió sano al stock en el último mes.</div>}
                </div>
              )}
            </div>
          </div>
        </div>

        {devolver ? (
          <HojaDevolver
            salida={devolver.row}
            destino={devolver.destino}
            yaVolvio={devolver.yaVolvio}
            sedeInicial={sede}
            enPortal={false}
            onCerrar={() => setDevolver(null)}
            onListo={({ camino }) => { buscar(""); setVista(camino === "sano" ? "stock" : "reclamo"); despues(); }}
          />
        ) : null}

        {ficha ? (
          <Ficha fila={ficha} verPrecios={verPrecios} onAccion={pedirAccion} onCambio={cargar} onCerrar={() => setFichaId("")} />
        ) : null}

        {capaAccion}
      </div>
    </div>
  );
}
