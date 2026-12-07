import { useCallback, useDeferredValue, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion } from "framer-motion";
import {
  AlertTriangle,
  CircleAlert,
  Building2,
  Check,
  CheckCircle2,
  ChevronDown,
  Copy,
  Download,
  Filter,
  FlaskConical,
  LoaderCircle,
  Layers3,
  Maximize2,
  Minimize2,
  Package,
  PackageCheck,
  PlusCircle,
  RotateCcw,
  Search,
  Settings2,
  Send,
  ShoppingCart,
  Sparkles,
  SquarePen,
  Table2,
  TreePine,
  Warehouse,
  X,
} from "lucide-react";
import { C } from "@/theme";
import { useToast } from "@/components/ui/Toast";
import EnviarAPanolModal from "@/features/panol/EnviarAPanolModal";
import { calcularPlanillaDeLinea, marcarAvisoPlanillaComoComprado } from "@/features/compras/planillaObrasApi";
import { exportarPlanillaXlsx } from "@/features/compras/planillaExcel";
import ProductoAsignadoControl from "@/features/materiales/ProductoAsignadoControl";
import { ensureObraMaterialSnapshotRow } from "@/features/materiales/api";
import { crearPedidosPlanillaObras } from "@/features/compras/purchaseRequestsApi";
import { guardarConfiguracionProductoObra } from "@/features/materiales/productosAsignadosApi";
import Cargando from "@/components/ui/Cargando";
import { plegarMenu } from "@/lib/menuLateral";
import PlanillaHerramientas from "./PlanillaHerramientas";
import PlanillaDetalle, { PlanillaFoto } from "./PlanillaDetalle";

const AGRUPACIONES = [
  { valor: "rubro", etiqueta: "Agrupar por rubro" },
  { valor: "proveedor", etiqueta: "Agrupar por proveedor" },
];

// Cada estado tiene un color y quiere decir lo mismo en toda la tabla. El pie
// los cuenta y, al tocar uno, la tabla muestra sólo ese.
const VISTAS = [
  { valor: "todo", etiqueta: "Todo", ayuda: "Cada celda muestra el estado más urgente de esa obra." },
  { valor: "falta", etiqueta: "Por pedir", color: "var(--text)", ayuda: "Falta y nadie lo pidió ni lo avisó." },
  { valor: "compras", etiqueta: "En compras", color: "var(--cyan)", ayuda: "Falta, pero ya tiene un pedido o un aviso de ingreso abierto." },
  { valor: "panol", etiqueta: "En pañol", color: "var(--teal)", ayuda: "Llegó y está apartado para la obra, sin retirar." },
  { valor: "entregado", etiqueta: "Entregado", color: "var(--green)", ayuda: "Ya salió del pañol hacia la obra." },
];

/** Cuánto hay de un estado en una celda de obra (o en los totales de una fila). */
function cantidadDeVista(celda, vista) {
  if (!celda) return 0;
  const pendiente = Number(celda.pendiente) || 0;
  const porPedir = Number(celda.porPedir ?? pendiente) || 0;
  if (vista === "falta") return porPedir;
  if (vista === "compras") return Math.max(0, pendiente - porPedir);
  if (vista === "panol") return Number(celda.enPanol) || 0;
  if (vista === "entregado") return Number(celda.egresado) || 0;
  return 0;
}

const ORIGENES = [
  { valor: "todos", etiqueta: "Todos", ayuda: "Todos los materiales de la planilla.", icono: Table2 },
  { valor: "matriz", etiqueta: "Matriz", ayuda: "Necesidad estándar definida para toda la línea.", icono: Layers3 },
  { valor: "opcional", etiqueta: "Configuración", ayuda: "Materiales agregados o cantidades modificadas por la configuración particular del barco.", icono: Sparkles },
  { valor: "adicional", etiqueta: "Adicionales", ayuda: "Extras incorporados específicamente para una obra.", icono: PlusCircle },
  { valor: "panol", etiqueta: "Desde pañol", ayuda: "Ítems incorporados desde movimientos o listas operativas de pañol.", icono: Warehouse },
  { valor: "secundario", etiqueta: "Producción", ayuda: "Laminación y Maderas: forman parte del costo productivo y conservan su circuito operativo propio.", icono: FlaskConical },
  { valor: "fuera_matriz", etiqueta: "A revisar", ayuda: "Filas históricas o manuales sin una clasificación confiable en la matriz.", icono: AlertTriangle },
];

const ORIGEN_TONOS = {
  matriz: { color: C.blue, fondo: C.blueL, borde: C.blueB, texto: "Matriz", icono: Layers3 },
  producto: { color: C.green, fondo: "var(--green-soft)", borde: C.greenB, texto: "Producto definido", icono: PackageCheck },
  opcional: { color: C.violet, fondo: C.violetL, borde: C.violetB, texto: "Config.", icono: Sparkles },
  adicional: { color: C.teal, fondo: C.tealL, borde: C.tealB, texto: "Adicional", icono: PlusCircle },
  panol: { color: C.cyan, fondo: C.cyanL, borde: C.cyanB, texto: "Pañol", icono: Warehouse },
  secundario: { color: C.violet, fondo: C.violetL, borde: C.violetB, texto: "Producción", icono: FlaskConical },
  laminacion: { color: C.blue, fondo: C.blueL, borde: C.blueB, texto: "Laminación", icono: FlaskConical },
  maderas: { color: C.cyan, fondo: C.cyanL, borde: C.cyanB, texto: "Maderas", icono: TreePine },
  fuera_matriz: { color: C.red, fondo: C.redL, borde: C.redB, texto: "A revisar", icono: AlertTriangle },
};

const FOCO_KEY = "klasea.compras.planilla.foco";

const MotionDiv = motion.div;
const MotionButton = motion.button;
const MotionI = motion.i;

const FILAS_POR_BLOQUE = {
  mobile: 24,
  desktop: 48,
};

const CARGA = {
  sin_matriz: {
    texto: "sin lista matriz",
    color: C.cyan,
    ayuda: "Esta línea todavía no tiene una lista matriz configurada.",
  },
  todo_llego: {
    texto: "obra completa",
    color: C.green,
    ayuda: "No quedan materiales pendientes en esta obra.",
  },
  con_pendientes: {
    texto: "requiere acción",
    color: "var(--cyan)",
    ayuda: "La obra todavía tiene faltantes por resolver.",
  },
};

const redondear = (value) => Math.round(Number(value || 0) * 100) / 100;
const mostrarNumero = (value) => {
  const n = redondear(value);
  return n ? String(n).replace(".", ",") : "—";
};

const CONCEPTOS_AVISO = [
  { patron: /\b(tv|televisor(?:es)?|smart\s*tv)\b/i, singular: "TV", plural: "TVs" },
  { patron: /\bpist[oó]n(?:es)?\b/i, singular: "Pistón", plural: "Pistones" },
  { patron: /\bgrupo(?:s)?\s+electr[oó]geno(?:s)?\b/i, singular: "Grupo electrógeno", plural: "Grupos electrógenos" },
  { patron: /\bmotor(?:es)?\b/i, singular: "Motor", plural: "Motores" },
  { patron: /\bcaja(?:s)?\s+de\s+piso\b/i, singular: "Caja de piso", plural: "Cajas de piso" },
  { patron: /\bbater[ií]a(?:s)?\b/i, singular: "Batería", plural: "Baterías" },
  { patron: /\bh[eé]lice(?:s)?\b/i, singular: "Hélice", plural: "Hélices" },
  { patron: /\bbomba(?:s)?\b/i, singular: "Bomba", plural: "Bombas" },
  { patron: /\bventana(?:s)?\b/i, singular: "Ventana", plural: "Ventanas" },
  { patron: /\bpuerta(?:s)?\b/i, singular: "Puerta", plural: "Puertas" },
  { patron: /\btanque(?:s)?\b/i, singular: "Tanque", plural: "Tanques" },
  { patron: /\binodoro(?:s)?\b/i, singular: "Inodoro", plural: "Inodoros" },
  { patron: /\bheladera(?:s)?\b/i, singular: "Heladera", plural: "Heladeras" },
  { patron: /\banafe(?:s)?\b/i, singular: "Anafe", plural: "Anafes" },
  { patron: /\bcable(?:s|ado)?\b/i, singular: "Cable", plural: "Cables" },
];

function capitalizarTitulo(value) {
  const texto = String(value || "").trim();
  if (!texto) return "Materiales";
  return texto.charAt(0).toLocaleUpperCase("es") + texto.slice(1);
}

function conceptoAviso(items = []) {
  const activos = items.filter((item) => Number(item.cantidad) > 0);
  const descripciones = activos.map((item) => String(item.descripcion || "").trim()).filter(Boolean);
  const cantidadTotal = activos.reduce((total, item) => total + (Number(item.cantidad) || 0), 0);
  const plural = cantidadTotal > 1 || activos.length > 1;

  const conceptoConocido = CONCEPTOS_AVISO.find(({ patron }) => (
    descripciones.length > 0 && descripciones.every((descripcion) => patron.test(descripcion))
  ));
  if (conceptoConocido) return plural ? conceptoConocido.plural : conceptoConocido.singular;

  const rubros = [...new Set(activos.map((item) => String(item.rubro || "").trim()).filter((rubro) => rubro && rubro !== "Sin rubro"))];
  if (activos.length > 1 && rubros.length === 1) return capitalizarTitulo(rubros[0]);

  if (descripciones.length === 1) {
    const resumen = descripciones[0]
      .replace(/\([^)]*\)/g, " ")
      .split(/\s+[·|–—-]\s+|\s{2,}/)[0]
      .replace(/\s+/g, " ")
      .trim();
    return capitalizarTitulo(resumen.split(" ").slice(0, 5).join(" "));
  }

  const cantidadItems = activos.length || items.length;
  return `${cantidadItems} ${cantidadItems === 1 ? "producto" : "productos"}`;
}

// A Compras sale un pedido por obra y la base le suma «· 52-26» a cada uno
// cuando son varias: el título lleva sólo el ítem, sin «52-26 + 52-27», que
// en la tarjeta de cada pedido confundía. Con una sola obra la base no suma
// nada, así que el código va acá y todos quedan «ítem · obra».
function tituloAvisoSugerido(items = [], obras = [], destino = "") {
  const activos = items.filter((item) => Number(item.cantidad) > 0);
  const concepto = conceptoAviso(activos.length ? activos : items);
  const codigos = [...new Set(
    (activos.length ? activos : items)
      .map((item) => item.obra_codigo)
      .filter(Boolean),
  )];
  const codigosFallback = obras.map((obra) => obra.codigo).filter(Boolean);
  const obrasTitulo = codigos.length ? codigos : codigosFallback;
  if (destino === "compras" && obrasTitulo.length > 1) return concepto;
  const resumenObras = obrasTitulo.length <= 3
    ? obrasTitulo.join(" + ")
    : `${obrasTitulo.slice(0, 3).join(" + ")} +${obrasTitulo.length - 3}`;
  return [concepto, resumenObras].filter(Boolean).join(" · ");
}


/**
 * El color comunica estado, no volumen, y va en la cifra: con 7 obras x 700
 * materiales, cada celda pintada de rojo hacía una pared donde nada se
 * destacaba. Sin relleno, lo que llama la atención es lo que nadie pidió.
 */
function CeldaCalor({ celda, vista }) {
  const vacio = <span className="celda-calor celda-vacia">·</span>;
  if (!celda) return vacio;

  if (celda.secundario) {
    const consumido = Number(celda.consumido || 0);
    const requerido = Number(celda.requerido || 0);
    const completo = requerido > 0 && consumido >= requerido;
    const texto = celda.soloConsumo
      ? (consumido > 0 ? mostrarNumero(consumido) : "—")
      : `${mostrarNumero(consumido).replace("—", "0")} / ${mostrarNumero(requerido).replace("—", "0")}`;
    return <span className="celda-calor"><b style={{ color: completo ? "var(--green)" : "var(--violet)", fontSize: 12.5 }}>{texto}</b></span>;
  }

  if (vista !== "todo") {
    const valor = cantidadDeVista(celda, vista);
    if (!(valor > 0)) return vacio;
    const meta = VISTAS.find((item) => item.valor === vista);
    return <span className="celda-calor"><b style={{ color: meta?.color }}>{mostrarNumero(valor)}</b></span>;
  }

  const partes = [
    { valor: "entregado", cantidad: Number(celda.egresado) || 0 },
    { valor: "panol", cantidad: Number(celda.enPanol) || 0 },
    { valor: "compras", cantidad: cantidadDeVista(celda, "compras") },
    { valor: "falta", cantidad: cantidadDeVista(celda, "falta") },
  ].filter((parte) => parte.cantidad > 0);
  if (celda.requiereProductoConcreto && !celda.productoDefinido) {
    return (
      <span className="celda-calor celda-definir-marca">
        <b style={{ color: "var(--violet)" }}>?</b>
        <small style={{ color: "var(--violet)" }}>elegir</small>
      </span>
    );
  }
  if (!partes.length) return <span className="celda-calor celda-vacia">—</span>;

  // Lo que hay que hacer primero manda: el número es eso y, si no es "por
  // pedir" (lo normal), lleva su nombre abajo. Cuando la obra tiene un poco de
  // cada cosa, la barra muestra cómo se reparte: verde lo entregado, teal lo
  // que espera en el pañol, cian lo pedido y gris lo que nadie pidió.
  const urgente = ["falta", "compras", "panol", "entregado"]
    .map((valor) => partes.find((parte) => parte.valor === valor))
    .find(Boolean);
  const meta = ESTADO_CELDA[urgente.valor];
  const total = partes.reduce((suma, parte) => suma + parte.cantidad, 0);
  const parcial = partes.length > 1;
  const todoEntregado = urgente.valor === "entregado";
  return (
    <span className={`celda-calor${parcial ? " es-parcial" : ""}`}>
      <b style={{ color: meta.color }}>
        {todoEntregado ? <Check size={14} strokeWidth={2.6} /> : mostrarNumero(urgente.cantidad)}
      </b>
      {urgente.valor !== "falta" || parcial ? <small style={{ color: meta.color }}>{meta.corto}</small> : null}
      {parcial ? (
        <i className="celda-barra" aria-hidden="true">
          {partes.map((parte) => (
            <i key={parte.valor} style={{ flexGrow: parte.cantidad / total, background: ESTADO_CELDA[parte.valor].barra }} />
          ))}
        </i>
      ) : null}
    </span>
  );
}

const ESTADO_CELDA = {
  falta: { color: "var(--text)", barra: "var(--border-2)", corto: "por pedir" },
  compras: { color: "var(--cyan)", barra: "var(--cyan)", corto: "en compras" },
  panol: { color: "var(--teal)", barra: "var(--teal)", corto: "en pañol" },
  entregado: { color: "var(--green)", barra: "var(--green)", corto: "entregado" },
};


function EstadoNumero({ value, tone = "neutral", suffix = "" }) {
  const color = tone === "danger" ? "var(--red)" : tone === "success" ? "var(--green)" : tone === "info" ? "var(--teal)" : "var(--text)";
  if (!(Number(value) > 0)) return <span style={{ color: "var(--border-2)" }}>—</span>;
  return (
    <span style={{ display: "inline-flex", alignItems: "baseline", gap: 3, color, fontSize: 14, fontWeight: tone === "danger" ? 600 : 500, fontVariantNumeric: "tabular-nums" }}>
      {mostrarNumero(value)}
      {suffix ? <small style={{ color: "var(--dim)", fontSize: 10, fontWeight: 400 }}>{suffix}</small> : null}
    </span>
  );
}

function DesgloseConfiguracion({ celda, unidad }) {
  const ajuste = Number(celda?.ajusteConfiguracion || 0);
  if (!ajuste) return null;
  const base = Number(celda?.baseRequerido || 0);
  const detalle = (celda?.configuraciones || [])
    .map((item) => `${item.nombre}: ${item.delta > 0 ? "+" : ""}${mostrarNumero(item.delta)} ${unidad}`)
    .join(" · ");
  return (
    <div title={detalle || "Cantidad ajustada por la configuración de esta obra"} style={{ marginTop: 3, color: C.violet, fontSize: 8.5, fontWeight: 700, lineHeight: 1.25 }}>
      {base > 0 ? `${mostrarNumero(base)} base ` : "Sólo configuración "}
      {ajuste > 0 ? "+" : "−"} {mostrarNumero(Math.abs(ajuste))}
    </div>
  );
}

function OrigenBadge({ origen, compacto = false }) {
  const meta = ORIGEN_TONOS[origen];
  if (!meta) return null;
  const Icon = meta.icono;
  return (
    <span
      title={ORIGENES.find((item) => item.valor === origen)?.ayuda}
      style={{
        display: "inline-flex",
        alignItems: "center",
        gap: 4,
        minWidth: 0,
        border: `1px solid ${meta.borde}`,
        background: meta.fondo,
        color: meta.color,
        borderRadius: 3,
        padding: compacto ? "1px 6px" : "3px 8px",
        fontSize: compacto ? 10 : 11,
        fontWeight: 500,
        lineHeight: 1.15,
        whiteSpace: "nowrap",
      }}
    >
      <Icon size={compacto ? 9 : 11} strokeWidth={2.3} />
      {meta.texto}
    </span>
  );
}

function fmtPrecioSecundario(precio) {
  if (!precio?.precio_unidad_matriz) return "Sin precio";
  const numero = Number(precio.precio_unidad_matriz).toLocaleString("es-AR", { maximumFractionDigits: 2 });
  return `${precio.moneda === "USD" ? "US$" : "$"} ${numero}`;
}

export default function PlanillaObrasPanel({ isMobile = false, onPedir, profile = null }) {
  const toast = useToast();
  const reducirMovimiento = useReducedMotion();
  // Técnica sólo manda pedidos a Compras; el aviso a pañol queda para el resto.
  const soloPedirACompras = profile?.role === "tecnica";
  const [linea, setLinea] = useState("K37");
  const [datos, setDatos] = useState(null);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState("");
  const [busqueda, setBusqueda] = useState("");
  const [agrupar, setAgrupar] = useState("rubro");
  const [soloPendientes, setSoloPendientes] = useState(false);
  const [soloSinOpcion, setSoloSinOpcion] = useState(false);
  const [obraFoco, setObraFoco] = useState("");
  const [vista, setVista] = useState("todo");
  const [origenFiltro, setOrigenFiltro] = useState("todos");
  const [elegidos, setElegidos] = useState(() => new Set());
  const [obrasAviso, setObrasAviso] = useState(() => new Set());
  const [selectorObrasAvisoAbierto, setSelectorObrasAvisoAbierto] = useState(false);
  const [avisoPreparacion, setAvisoPreparacion] = useState(null);
  const [comprasBusy, setComprasBusy] = useState(false);
  const [gruposCerrados, setGruposCerrados] = useState(() => new Set());
  const [panolPrefill, setPanolPrefill] = useState(null);
  const [productoBusy, setProductoBusy] = useState("");
  const [exportando, setExportando] = useState(false);
  const [densidad, setDensidad] = useState("comoda");
  const [anchoMaterial, setAnchoMaterial] = useState(360);
  const [anchoObra, setAnchoObra] = useState(110);
  const [detalle, setDetalle] = useState(null);
  const [foto, setFoto] = useState(null);
  const [filtrosAbiertos, setFiltrosAbiertos] = useState(false);
  const [vistaAbierta, setVistaAbierta] = useState(false);
  // Modo foco: menú plegado, sin encabezado y la tabla a todo el alto.
  const [foco, setFoco] = useState(() => {
    try { return localStorage.getItem(FOCO_KEY) === "1"; } catch { return false; }
  });
  const [altoTabla, setAltoTabla] = useState(null);
  const tablaRef = useRef(null);
  const filasPorBloque = isMobile ? FILAS_POR_BLOQUE.mobile : FILAS_POR_BLOQUE.desktop;
  const [limiteFilas, setLimiteFilas] = useState(filasPorBloque);
  const solicitudRef = useRef(0);
  const detalleTriggerRef = useRef(null);
  const buscadorRef = useRef(null);
  const busquedaDiferida = useDeferredValue(busqueda);

  const cargar = useCallback(async (cual, { refrescar = false } = {}) => {
    const solicitud = ++solicitudRef.current;
    setCargando(true);
    try {
      const resultado = await calcularPlanillaDeLinea(cual, { refrescar });
      if (solicitud !== solicitudRef.current) return;
      setDatos(resultado);
      setError("");
    } catch (e) {
      if (solicitud !== solicitudRef.current) return;
      setError(e.message || "No se pudo armar la planilla.");
    } finally {
      if (solicitud === solicitudRef.current) setCargando(false);
    }
  }, []);

  useEffect(() => { cargar(linea); }, [cargar, linea]);

  useEffect(() => {
    plegarMenu(foco && !isMobile ? true : null);
    try { localStorage.setItem(FOCO_KEY, foco ? "1" : "0"); } catch { /* sin almacenamiento */ }
  }, [foco, isMobile]);
  useEffect(() => () => plegarMenu(null), []);

  function cambiarLinea(value) {
    if (value !== linea) {
      setDatos(null);
      setCargando(true);
    }
    setLinea(value);
    setElegidos(new Set());
    setObrasAviso(new Set());
    setSelectorObrasAvisoAbierto(false);
    setAvisoPreparacion(null);
    setObraFoco("");
    setVista("todo");
    setOrigenFiltro("todos");
    setSoloSinOpcion(false);
    setDetalle(null);
    setGruposCerrados(new Set());
  }

  function aplicarVista(config) {
    cambiarLinea(config.linea);
    setObraFoco(typeof config.obraFoco === "string" ? config.obraFoco : "");
    setBusqueda(typeof config.busqueda === "string" ? config.busqueda : "");
    setAgrupar(AGRUPACIONES.some(v => v.valor === config.agrupar) ? config.agrupar : "rubro");
    setVista(VISTAS.some(v => v.valor === config.vista) ? config.vista : "todo");
    setOrigenFiltro(ORIGENES.some(v => v.valor === config.origenFiltro) ? config.origenFiltro : "todos");
    setSoloPendientes(config.soloPendientes === true);
    setSoloSinOpcion(config.soloSinOpcion === true);
  }

  function abrirDetalle(event, fila, obraId = obraFoco) {
    event.stopPropagation();
    detalleTriggerRef.current = event.currentTarget;
    setDetalle({ filaId: fila.id, obraId });
  }

  function cerrarDetalle() {
    setDetalle(null);
    detalleTriggerRef.current?.focus({ preventScroll: true });
  }

  const filaDetalle = detalle ? datos?.filas.find(fila => fila.id === detalle.filaId) : null;
  const obraDetalle = detalle ? datos?.obras.find(obra => obra.id === detalle.obraId) : null;

  const obraSeleccionada = useMemo(
    () => datos?.obras.find((obra) => obra.id === obraFoco) || null,
    [datos, obraFoco],
  );

  const catalogoPorId = useMemo(
    () => new Map((datos?.catalogo ?? []).map((material) => [material.id, material])),
    [datos],
  );

  const compatiblesPorRequisito = useMemo(() => {
    const mapa = new Map();
    for (const link of datos?.productosCompatibles ?? []) {
      const lista = mapa.get(link.requisito_material_id) ?? [];
      lista.push(link);
      mapa.set(link.requisito_material_id, lista);
    }
    return mapa;
  }, [datos]);

  const obrasVisibles = useMemo(() => {
    if (!datos) return [];
    return obraSeleccionada ? [obraSeleccionada] : datos.obras;
  }, [datos, obraSeleccionada]);

  const obrasAvisoSeleccionadas = useMemo(
    () => (datos?.obras ?? []).filter((obra) => obrasAviso.has(obra.id)),
    [datos, obrasAviso],
  );
  // Las obras a las que va el pedido o el aviso. Sin ninguna marcada, la que se
  // está mirando.
  const obrasPedido = obrasAvisoSeleccionadas.length
    ? obrasAvisoSeleccionadas
    : obraSeleccionada ? [obraSeleccionada] : [];

  const cantidadPendiente = useCallback((fila) => (
    obraFoco ? (fila.porObra[obraFoco]?.pendiente || 0) : fila.totales.pendiente
  ), [obraFoco]);

  /**
   * Cuanto hay que comprar de esta fila.
   *
   * Sin foco de obra la cuenta YA VIENE HECHA del API, y viene hecha por
   * familia: un requisito y sus productos concretos son una sola necesidad, y
   * lo libre de cualquiera de ellos la cubre. Recalcularla aca fila por fila es
   * lo que hacia que 'TV 24" · Samsung' pidiera comprar 1 mientras habia ocho
   * 'TV 24"' y dos Noblex libres en el pañol: el panel tenia su propia copia de
   * la cuenta y pisaba la del API.
   *
   * Con una obra en foco hay que rehacerla, porque el pendiente pasa a ser solo
   * el de ese barco; ahi tambien se descuenta el stock de toda la familia.
   */
  const cantidadComprar = useCallback((fila) => {
    if (!obraFoco) return redondear(Math.max(0, Number(fila.faltaComprar) || 0));
    const libre = Number(fila.enPanolLibreFamilia ?? fila.enPanolLibre) || 0;
    const celda = fila.porObra[obraFoco];
    const porPedir = Number(celda?.porPedir ?? celda?.pendiente) || 0;
    return redondear(Math.max(0, porPedir - libre));
  }, [obraFoco]);

  const conteoOrigen = useMemo(() => {
    const filas = datos?.filas.filter((fila) => !obraFoco || fila.porObra[obraFoco]) ?? [];
    return Object.fromEntries(ORIGENES.map((item) => [
      item.valor,
      item.valor === "todos"
        ? filas.length
        : filas.filter((fila) => fila.origenes?.includes(item.valor)).length,
    ]));
  }, [datos, obraFoco]);

  const grupos = useMemo(() => {
    if (!datos) return [];
    const q = busquedaDiferida.trim().toLocaleLowerCase("es");
    const filtradas = datos.filas.filter((fila) => {
      if (obraFoco && !fila.porObra[obraFoco]) return false;
      if (origenFiltro !== "todos" && !fila.origenes?.includes(origenFiltro)) return false;
      if (soloPendientes && !(cantidadPendiente(fila) > 0)) return false;
      if (vista !== "todo" && !fila.secundario
        && !(cantidadDeVista(obraFoco ? fila.porObra[obraFoco] : fila.totales, vista) > 0)) return false;
      if (soloSinOpcion) {
        const celda = obraFoco ? fila.porObra[obraFoco] : null;
        if (!celda?.requiereProductoConcreto || celda.productoDefinido) return false;
      }
      if (!q) return true;
      return [fila.descripcion, fila.codigo, fila.proveedor, fila.rubro]
        .some((campo) => String(campo || "").toLocaleLowerCase("es").includes(q));
    });
    const mapa = new Map();
    for (const fila of filtradas) {
      const clave = agrupar === "rubro" ? fila.rubro : (fila.proveedor || "Sin proveedor");
      if (!mapa.has(clave)) mapa.set(clave, []);
      mapa.get(clave).push(fila);
    }
    return [...mapa.entries()]
      .map(([nombre, filas]) => ({
        nombre,
        filas,
        secundarios: filas.filter((fila) => fila.secundario).length,
        pendientes: filas.filter((fila) => !fila.secundario && cantidadPendiente(fila) > 0).length,
        aComprar: filas.filter((fila) => !fila.secundario && cantidadComprar(fila) > 0).length,
        sinProveedor: nombre === "Sin proveedor",
      }))
      .sort((a, b) => {
        if (a.sinProveedor !== b.sinProveedor) return a.sinProveedor ? 1 : -1;
        return a.nombre.localeCompare(b.nombre, "es");
      });
  }, [datos, busquedaDiferida, agrupar, soloPendientes, soloSinOpcion, obraFoco, origenFiltro, vista, cantidadPendiente, cantidadComprar]);

  const filasVisibles = useMemo(() => grupos.flatMap((grupo) => grupo.filas), [grupos]);
  const gruposRenderizados = useMemo(() => {
    let restantes = limiteFilas;
    const resultado = [];

    for (const grupo of grupos) {
      if (restantes <= 0) break;
      const filasRenderizadas = grupo.filas.slice(0, restantes);
      if (!filasRenderizadas.length) continue;
      resultado.push({ ...grupo, filasRenderizadas });
      restantes -= filasRenderizadas.length;
    }

    return resultado;
  }, [grupos, limiteFilas]);
  const cantidadRenderizada = useMemo(
    () => gruposRenderizados.reduce((total, grupo) => total + grupo.filasRenderizadas.length, 0),
    [gruposRenderizados],
  );
  const quedanFilas = cantidadRenderizada < filasVisibles.length;
  const seleccionados = useMemo(
    // La selección pertenece al aviso, no al filtro visual. Así, al enfocar un
    // requisito para resolverlo no desaparecen los otros materiales elegidos.
    () => (datos?.filas ?? []).filter((fila) => elegidos.has(fila.id)),
    [datos, elegidos],
  );

  const resumenFoco = useMemo(() => {
    const filas = datos?.filas.filter((fila) => !obraFoco || fila.porObra[obraFoco]) ?? [];
    const porEstado = Object.fromEntries(VISTAS.filter((item) => item.valor !== "todo").map((item) => [
      item.valor,
      filas.filter((fila) => !fila.secundario && cantidadDeVista(obraFoco ? fila.porObra[obraFoco] : fila.totales, item.valor) > 0).length,
    ]));
    return {
      porEstado,
      materiales: filas.length,
      pendientes: filas.filter((fila) => cantidadPendiente(fila) > 0).length,
      enPanol: filas.filter((fila) => {
        const celda = obraFoco ? fila.porObra[obraFoco] : null;
        return obraFoco ? celda?.enPanol > 0 : fila.totales.enPanol > 0;
      }).length,
      entregados: filas.filter((fila) => {
        const celda = obraFoco ? fila.porObra[obraFoco] : null;
        return obraFoco ? celda?.egresado > 0 : fila.totales.egresado > 0;
      }).length,
      aComprar: filas.filter((fila) => cantidadComprar(fila) > 0).length,
      secundarios: filas.filter((fila) => fila.secundario).length,
    };
  }, [datos, obraFoco, cantidadPendiente, cantidadComprar]);

  useEffect(() => {
    setLimiteFilas(filasPorBloque);
  }, [filasPorBloque, linea, obraFoco, busquedaDiferida, agrupar, soloPendientes, soloSinOpcion, origenFiltro, vista, datos]);

  function cargarMasFilas() {
    setLimiteFilas((actual) => Math.min(filasVisibles.length, actual + filasPorBloque));
  }

  function manejarScrollPlanilla(event) {
    const contenedor = event.currentTarget;
    const distanciaAlFinal = contenedor.scrollHeight - contenedor.scrollTop - contenedor.clientHeight;
    if (distanciaAlFinal <= 320 && quedanFilas) cargarMasFilas();
  }

  function alternarFila(id) {
    if (datos?.filas.find((fila) => fila.id === id)?.secundario) return;
    setElegidos((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
  }

  function alternarGrupo(grupo) {
    const ids = grupo.filas.filter((fila) => !fila.secundario).map((fila) => fila.id);
    if (!ids.length) return;
    const todosPuestos = ids.every((id) => elegidos.has(id));
    setElegidos((prev) => {
      const next = new Set(prev);
      for (const id of ids) {
        if (todosPuestos) next.delete(id); else next.add(id);
      }
      return next;
    });
  }

  function alternarCerrado(nombre) {
    setGruposCerrados((prev) => {
      const next = new Set(prev);
      if (next.has(nombre)) next.delete(nombre); else next.add(nombre);
      return next;
    });
  }

  function cambiarObra(value) {
    setObraFoco(value);
    setElegidos(new Set());
    setSoloSinOpcion(false);
    if (value) setObrasAviso(new Set([value]));
  }

  function alternarObraAviso(id) {
    setObrasAviso((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id); else next.add(id);
      return next;
    });
  }

  /**
   * El stock libre del pañol es uno solo por familia (un requisito y sus
   * productos). Antes cada fila elegida arrancaba con el stock entero de su
   * familia, y si se elegían "TV 24\"" y "TV 24\" · Samsung" el mismo televisor
   * cubría a las dos. Se reparte una vez, en el orden en que se recorre.
   */
  function stockLibreCompartido() {
    const restante = new Map();
    return {
      usar(fila, cantidad) {
        const clave = fila.familiaId || fila.id;
        if (!restante.has(clave)) restante.set(clave, Number(fila.enPanolLibreFamilia ?? fila.enPanolLibre) || 0);
        const usado = Math.min(restante.get(clave), Math.max(0, Number(cantidad) || 0));
        restante.set(clave, redondear(restante.get(clave) - usado));
        return usado;
      },
    };
  }

  function lineasDePedido() {
    const renglones = [];
    let cubiertos = 0;
    for (const fila of seleccionados) {
      const pendiente = cantidadPendiente(fila);
      const aPedir = cantidadComprar(fila);
      if (pendiente > 0 && aPedir === 0) {
        cubiertos += 1;
        continue;
      }
      const cantidad = aPedir > 0 ? aPedir : 1;
      renglones.push(`${cantidad} ${fila.unidad}  ${fila.descripcion}${fila.codigo ? ` (${fila.codigo})` : ""}`);
    }
    return { renglones, cubiertos };
  }

  function opcionesPendientesPara(obrasObjetivo = [], soloLoQueEntraAlAviso = false) {
    const pendientes = [];
    const stockLibre = stockLibreCompartido();
    for (const fila of seleccionados) {
      for (const obra of obrasObjetivo) {
        const celda = fila.porObra[obra.id];
        if (soloLoQueEntraAlAviso) {
          const pendiente = Number(celda?.pendiente || 0);
          if (!(pendiente > 0) || celda?.avisoPendiente) continue;
          if (!(pendiente - stockLibre.usar(fila, pendiente) > 0)) continue;
        }
        if (celda?.requiereProductoConcreto && !celda.productoDefinido) {
          pendientes.push({ fila, obra });
        }
      }
    }
    return pendientes;
  }

  function validarOpcionesPara(obrasObjetivo, accion, soloLoQueEntraAlAviso = false) {
    const pendientes = opcionesPendientesPara(obrasObjetivo, soloLoQueEntraAlAviso);
    if (!pendientes.length) return true;
    const primero = pendientes[0];
    const nombres = pendientes.slice(0, 3).map(({ fila, obra }) => `${fila.descripcion} (${obra.codigo})`);
    const restantes = pendientes.length - nombres.length;

    // Lleva al operario exactamente al requisito que falta. No usamos
    // cambiarObra porque ese flujo limpia la selección; acá debe conservarse.
    setObraFoco(primero.obra.id);
    setBusqueda(primero.fila.descripcion);
    setOrigenFiltro("todos");
    setSoloPendientes(false);
    setSoloSinOpcion(true);
    setGruposCerrados(new Set());
    setDetalle(null);
    setSelectorObrasAvisoAbierto(false);
    setTimeout(() => buscadorRef.current?.scrollIntoView?.({ behavior: "smooth", block: "start" }), 0);

    toast.error(`Falta definir: ${nombres.join(" · ")}${restantes > 0 ? ` · +${restantes} más` : ""}. Te lo mostramos en pantalla; tu selección sigue guardada para ${accion}.`);
    return false;
  }

  function abrirFicha(evento, materialId) {
    evento.stopPropagation();
    window.open(`/catalogo-maestro?material=${materialId}`, "_blank", "noopener");
  }

  function abrirImagen(evento, fila) {
    evento.stopPropagation();
    if (fila.imagenUrl) setFoto(fila);
  }

  async function cambiarProductoObra(row, configuracion) {
    if (!obraSeleccionada?.id || !row?.requisitoMaterialId) return;
    setProductoBusy(row.id);
    try {
      let snapshotId = row.configuracionSnapshotId || row.snapshotId || null;
      if (!snapshotId) {
        const creado = await ensureObraMaterialSnapshotRow(obraSeleccionada.id, {
          requisitoMaterialId: row.requisitoMaterialId,
          materialId: row.requisitoMaterialId,
          productoMaterialId: row.productoMaterialId || null,
          descripcion: row.descripcion,
          codigo: row.codigo || null,
          cantidad: row.cantidad,
          unidad: row.unidad,
          proveedor: row.proveedor || null,
          rubro: row.rubro || null,
          source: "matriz",
          tipo: "base",
          estado: "pendiente",
          especificaciones: row.especificaciones || {},
        });
        snapshotId = creado?.id || null;
      }
      if (!snapshotId) throw new Error("No se pudo preparar el requisito de esta obra.");

      await guardarConfiguracionProductoObra({
        snapshotId,
        productoMaterialId: configuracion.productoMaterialId || null,
        especificaciones: configuracion.especificaciones || {},
        origen: "planilla_compras_obra",
      });
      await cargar(linea);
      const producto = catalogoPorId.get(configuracion.productoMaterialId);
      toast.success(producto
        ? `${producto.descripcion} quedó definido para ${obraSeleccionada.codigo}.`
        : `El producto de ${row.descripcion} quedó sin definir.`);
    } catch (e) {
      toast.error(e?.message || "No se pudo guardar el producto de esta obra.");
    } finally {
      setProductoBusy("");
    }
  }

  function copiar() {
    const { renglones, cubiertos } = lineasDePedido();
    if (!renglones.length) {
      toast.info(`Lo elegido ya está libre en el pañol (${cubiertos}). No hay nada para comprar.`);
      return;
    }
    const obra = obraSeleccionada ? ` · ${obraSeleccionada.codigo}` : "";
    navigator.clipboard?.writeText(`Pedido ${linea}${obra}\n\n${renglones.join("\n")}`)
      .then(() => toast.success(`${renglones.length} renglones copiados${cubiertos ? ` · ${cubiertos} ya están en el pañol` : ""}.`))
      .catch(() => toast.error("No se pudo copiar."));
  }

  // Arma el borrador con lo seleccionado, repartido por obra. Sirve para el aviso
  // a pañol (material ya comprado) y para el pedido a Compras (material por comprar).
  function avisarPanol(destino = "panol") {
    const paraCompras = destino === "compras";
    // Sin obras marcadas, la obra que se está mirando es la del pedido.
    const obrasObjetivo = obrasAvisoSeleccionadas.length
      ? obrasAvisoSeleccionadas
      : obraSeleccionada ? [obraSeleccionada] : [];
    if (!obrasObjetivo.length) {
      setSelectorObrasAvisoAbierto(true);
      toast.info(paraCompras ? "Marcá para qué obras es el pedido." : "Marcá para qué obras es el aviso.");
      return;
    }
    if (!validarOpcionesPara(obrasObjetivo, paraCompras ? "pedir a compras" : "avisar a pañol", true)) return;

    let yaAvisados = 0;
    let cubiertos = 0;
    const items = [];
    // El stock libre se reparte una vez, en el orden de las obras, para no
    // usar la misma existencia como cobertura de dos barcos ni de dos filas de
    // la misma familia: pedirle al pañol un 'TV 24" · Samsung' cuando tiene
    // ocho 'TV 24"' en el estante es hacerlo buscar al pedo.
    const stockLibre = stockLibreCompartido();

    for (const fila of seleccionados) {
      for (const obra of obrasObjetivo) {
        const celda = fila.porObra[obra.id];
        const pendiente = Number(celda?.pendiente || 0);
        if (!(pendiente > 0)) continue;
        if (celda.avisoPendiente || (paraCompras && celda.pedidoAbierto)) {
          yaAvisados += 1;
          continue;
        }

        const cantidad = redondear(Math.max(0, pendiente - stockLibre.usar(fila, pendiente)));
        if (!(cantidad > 0)) {
          cubiertos += 1;
          continue;
        }

        const productoId = celda.productoMaterialId || fila.id;
        const producto = catalogoPorId.get(productoId) || null;
        items.push({
          descripcion: producto?.descripcion || fila.descripcion,
          codigo: producto?.codigo || fila.codigo || "",
          cantidad,
          cantidadMaxima: cantidad,
          unidad: producto?.unidad_medida || fila.unidad || "unidad",
          material_id: productoId,
          requisito_material_id: celda.requisitoId || fila.requisitoId || fila.id,
          // Al pañol se le avisa sobre el renglón ya pedido; a Compras sólo se
          // le pide sobre uno que nadie pidió (si no hay, la base crea uno).
          obra_snapshot_item_id: (paraCompras ? celda.snapshotLibreId : celda.snapshotId) || null,
          // Si la obra no tenía renglón, el nuevo guarda la cantidad base de la
          // matriz. Si ya tenía (recibido en parte, por ejemplo), el nuevo
          // representa sólo lo que se pide ahora.
          cantidad_base: celda.configuracionSnapshotId ? null : (celda.baseRequerido ?? null),
          obra_id: obra.id,
          obra_codigo: obra.codigo,
          proveedor: producto?.proveedor || fila.proveedor || "",
          rubro: fila.rubro || "",
          es_adicional: celda.desdeMatriz === false,
        });
      }
    }

    if (!items.length) {
      if (yaAvisados) toast.info(paraCompras ? "Lo elegido ya tiene un pedido o un aviso abierto." : "Lo elegido ya tiene un aviso de recepción abierto en pañol.");
      else if (cubiertos) toast.info("Lo elegido ya puede cubrirse con stock libre del pañol.");
      else toast.info(paraCompras ? "No hay cantidades pendientes para pedir en las obras elegidas." : "No hay cantidades pendientes para avisar en las obras elegidas.");
      return;
    }

    const codigos = obrasObjetivo.map((obra) => obra.codigo);
    setAvisoPreparacion({
      destino,
      lote: crypto.randomUUID(),
      titulo: tituloAvisoSugerido(items, obrasObjetivo, destino),
      tituloManual: false,
      observaciones: paraCompras
        ? `Pedido para ${codigos.join(", ")} creado desde la planilla de ${linea}.`
        : `Material ya comprado para ${codigos.join(", ")}. Aviso creado desde la planilla de ${linea}.`,
      items,
      obras: obrasObjetivo,
      yaAvisados,
      cubiertos,
    });
  }

  function cambiarCantidadAviso(indice, valor) {
    setAvisoPreparacion((current) => {
      if (!current) return current;
      const items = current.items.map((item, itemIndex) => (
        itemIndex === indice ? { ...item, cantidad: valor } : item
      ));
      return {
        ...current,
        items,
        titulo: current.tituloManual ? current.titulo : tituloAvisoSugerido(items, current.obras, current.destino),
      };
    });
  }

  // Un pedido a Compras por obra: cada barco queda con su propio seguimiento y
  // los renglones pasan a "pedido" en la lista de la obra. Lo hace la base en
  // una sola operación: o se crean todos los pedidos o ninguno.
  async function crearPedidosCompras(items) {
    if (comprasBusy) return;
    const preparacion = avisoPreparacion;
    setComprasBusy(true);
    try {
      const { pedidos, reutilizado } = await crearPedidosPlanillaObras({
        titulo: preparacion.titulo.trim(),
        observaciones: preparacion.observaciones.trim(),
        lote: preparacion.lote,
        items: items.map((item) => ({
          obra_id: item.obra_id,
          snapshot_id: item.obra_snapshot_item_id || null,
          requisito_material_id: item.requisito_material_id || null,
          material_id: item.material_id || null,
          description: item.descripcion,
          codigo: item.codigo || null,
          quantity: Number(item.cantidad),
          cantidad_base: item.cantidad_base ?? null,
          unit: item.unidad || "unidad",
          proveedor: item.proveedor || null,
          rubro: item.rubro || null,
        })),
      });
      const obrasTexto = pedidos.map((pedido) => pedido.codigo).filter(Boolean).join(", ");
      toast.success(reutilizado
        ? "Ese pedido ya estaba creado."
        : `${pedidos.length === 1 ? "Pedido creado" : `${pedidos.length} pedidos creados`} en Compras${obrasTexto ? ` (${obrasTexto})` : ""} con ${items.length} renglón${items.length === 1 ? "" : "es"}.`);
      setAvisoPreparacion(null);
      setElegidos(new Set());
      cargar(linea);
    } catch (e) {
      toast.error(`${e?.message || "No se pudo crear el pedido a compras."} No se creó ningún pedido.`);
    } finally {
      setComprasBusy(false);
    }
  }

  function continuarAvisoPanol() {
    if (!avisoPreparacion?.titulo?.trim()) {
      toast.info("Escribí un título para identificar el aviso.");
      return;
    }
    const paraCompras = avisoPreparacion.destino === "compras";
    // Al pañol se le avisa hasta lo que falta. A Compras se le pide lo que
    // falta o más (repuesto), nunca menos: la lista de la obra da por pedido
    // todo el renglón y lo que quedara afuera no se volvería a pedir.
    const cantidadesInvalidas = avisoPreparacion.items.some((item) => {
      const cantidad = Number(item.cantidad);
      const maximo = Number(item.cantidadMaxima || 0);
      if (!Number.isFinite(cantidad) || cantidad < 0) return true;
      return paraCompras ? cantidad > 0 && cantidad < maximo : cantidad > maximo;
    });
    if (cantidadesInvalidas) {
      toast.info(paraCompras
        ? "Cada renglón va con lo que falta (o más) o en 0 para no pedirlo."
        : "Revisá las cantidades: no pueden superar lo pendiente de cada obra.");
      return;
    }
    const items = avisoPreparacion.items
      .filter((item) => Number(item.cantidad) > 0)
      .map((item) => {
        const itemFinal = { ...item, cantidad: redondear(Number(item.cantidad)) };
        delete itemFinal.cantidadMaxima;
        return itemFinal;
      });
    if (!items.length) {
      toast.info(avisoPreparacion.destino === "compras" ? "Indicá al menos una unidad para crear el pedido." : "Indicá al menos una unidad para crear el aviso.");
      return;
    }
    if (avisoPreparacion.destino === "compras") {
      crearPedidosCompras(items);
      return;
    }
    const obrasConItems = new Set(items.map((item) => item.obra_id).filter(Boolean));
    const [obraPrincipal, ...obrasExtra] = avisoPreparacion.obras.filter((obra) => obrasConItems.has(obra.id));
    setPanolPrefill({
      titulo: avisoPreparacion.titulo.trim(),
      sede: "",
      obraId: obraPrincipal?.id || "",
      obrasExtra: obrasExtra.map((obra) => obra.id),
      prioridad: "media",
      observaciones: avisoPreparacion.observaciones.trim(),
      origen: "obra_matriz",
      items,
    });
    setAvisoPreparacion(null);
  }

  async function exportar() {
    if (!datos || exportando) return;
    setExportando(true);
    try {
      const resultado = await exportarPlanillaXlsx({
        linea: datos.linea,
        obraSeleccionada,
        obras: obrasVisibles,
        grupos,
        cantidadComprar,
        catalogo: datos.catalogo,
      });
      toast.success(`${resultado.materiales} materiales exportados en un Excel con resumen y detalle.`);
    } catch (e) {
      toast.error(e?.message || "No se pudo generar el Excel.");
    } finally {
      setExportando(false);
    }
  }

  const panel = {
    background: "var(--panel-solid)",
    border: `1px solid ${C.border}`,
    borderRadius: 3,
    backdropFilter: "var(--glass-filter)",
    WebkitBackdropFilter: "var(--glass-filter)",
  };
  const control = {
    border: `1px solid ${C.border2}`,
    background: "var(--panel-solid)",
    color: C.text,
    borderRadius: 3,
    padding: "8px 10px",
    fontFamily: C.sans,
    fontSize: 12.5,
    fontWeight: 500,
    outline: "none",
    cursor: "pointer",
  };
  const th = {
    position: "sticky",
    top: 0,
    zIndex: 12,
    background: "var(--panel-solid)",
    textAlign: "center",
    fontSize: 10.5,
    fontWeight: 500,
    letterSpacing: "0.14em",
    textTransform: "uppercase",
    color: C.dim,
    padding: "11px 7px",
    borderBottom: `1px solid ${C.border}`,
    boxShadow: `inset 0 -1px 0 ${C.border}`,
    whiteSpace: "nowrap",
  };
  const colFija = {
    position: "sticky",
    left: 0,
    zIndex: 2,
    background: "var(--panel-solid)",
    borderRight: `1px solid ${C.border}`,
  };

  const columnas = obraSeleccionada ? 8 : 3 + obrasVisibles.length;

  // La tabla ocupa lo que queda de pantalla debajo de ella (menos el pie). Se
  // mide en vez de restar un número fijo: arriba cambian los filtros, la banda
  // de "se elige por barco" y el modo foco.
  useLayoutEffect(() => {
    if (isMobile) return undefined;
    const medir = () => {
      const caja = tablaRef.current;
      if (!caja) return;
      const arriba = caja.getBoundingClientRect().top + (caja.closest(".ka-shell-content")?.scrollTop || 0);
      setAltoTabla(Math.max(320, Math.round(window.innerHeight - Math.max(arriba, 0) - 64)));
    };
    medir();
    window.addEventListener("resize", medir);
    return () => window.removeEventListener("resize", medir);
  });
  const cantidadFiltrosActivos = [
    vista !== "todo",
    origenFiltro !== "todos",
    agrupar !== "rubro",
    soloPendientes,
    soloSinOpcion,
  ].filter(Boolean).length;

  return (
    <div className={`planilla-obras planilla-${densidad}`} style={{ display: "grid", gap: 12, padding: isMobile ? 12 : 0, minWidth: 0 }}>
      <style>{`
        .planilla-obras .planilla-fila { transition: background .16s ease, box-shadow .18s ease; }
        .planilla-obras .planilla-fila:hover { background: var(--panel-2); }
        .planilla-obras .planilla-fila:hover .planilla-celda-fija { background: var(--panel-2); }
        .planilla-obras .planilla-fila:focus-visible { outline: 2px solid ${C.blue}; outline-offset: -2px; }
        .planilla-obras .planilla-check:focus-visible { outline: 2px solid ${C.blue}; outline-offset: 2px; }
        .planilla-obras button:focus-visible, .planilla-obras select:focus-visible, .planilla-obras input:focus-visible, .planilla-obras textarea:focus-visible { outline: 2px solid ${C.blue}; outline-offset: 2px; }
        .planilla-obras .planilla-ficha { transition: opacity .15s, border-color .15s, color .15s; }
        .planilla-obras .planilla-thumb { transition: transform .15s ease, border-color .15s ease, box-shadow .15s ease; }
        .planilla-obras .planilla-thumb:hover { transform: scale(1.06); border-color: ${C.blueB}; box-shadow: 0 5px 14px rgba(15,23,42,.18); }
        .planilla-obras .planilla-contexto { display: block; }
        .planilla-obras .planilla-filtros { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
        .planilla-obras .planilla-buscador { flex: 1 1 300px; }
        .planilla-obras .planilla-workspace { display: grid; grid-template-columns: minmax(0, 1fr); gap: 12px; align-items: start; min-width: 0; }
        .planilla-obras .planilla-workspace.con-detalle { grid-template-columns: minmax(0, 1fr) 340px; }
        .planilla-obras .planilla-detalle { display: grid; gap: 16px; padding: 18px; background: var(--panel-solid); border: 1px solid var(--border); border-radius: 14px; color: var(--text); max-height: 72vh; overflow-y: auto; animation: planilla-entrada .18s ease-out; }
        @keyframes planilla-entrada { from { opacity: 0; transform: translateX(8px); } to { opacity: 1; transform: translateX(0); } }
        .planilla-obras .planilla-celda-detalle { display: block; width: 100%; min-height: 44px; padding: 0; border: 1px solid transparent; border-radius: 3px; background: transparent; color: inherit; cursor: pointer; }
        .planilla-obras .celda-calor { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 1px; height: 48px; padding: 0 8px; font-family: inherit; font-variant-numeric: tabular-nums; }
        .planilla-obras .celda-calor > b { display: inline-flex; align-items: center; font-size: 15px; font-weight: 500; line-height: 1.1; }
        .planilla-obras .celda-calor > small { font-size: 10px; font-weight: 500; line-height: 1.2; letter-spacing: .02em; white-space: nowrap; }
        .planilla-obras .celda-calor.es-parcial { padding-bottom: 6px; }
        .planilla-obras .celda-barra { position: absolute; left: 10px; right: 10px; bottom: 6px; display: flex; gap: 2px; height: 3px; }
        .planilla-obras .celda-barra > i { display: block; min-width: 3px; border-radius: 2px; }
        .planilla-obras .celda-vacia { color: var(--border-2); font-weight: 400; }
        .planilla-obras .planilla-celda-detalle:hover { border-color: var(--blue); }
        .planilla-obras .planilla-celda-detalle[aria-pressed="true"] { outline: 2px solid var(--blue); outline-offset: -2px; }
        .planilla-obras .planilla-nombre { display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; width: 100%; padding: 0; background: transparent; border: none; text-align: left; color: var(--text); font: inherit; font-size: 15px; font-weight: 500; cursor: pointer; line-height: 1.3; }
        .planilla-obras .planilla-nombre:hover { color: var(--blue); }
        .planilla-compacta .planilla-celda-fija { padding-block: 5px !important; }
        .planilla-compacta .planilla-nombre { font-size: 12px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        .planilla-compacta .planilla-origen-fila { display: none !important; }
        .planilla-compacta .planilla-celda-detalle { min-height: 34px; }
        .planilla-compacta .celda-calor { height: 38px; }
        .planilla-compacta .celda-calor > small { display: none; }
        .planilla-obras .planilla-pie { display: flex; align-items: center; gap: 4px 18px; flex-wrap: wrap; padding: 10px 2px 0; }
        .planilla-obras .planilla-pie button { display: inline-flex; align-items: baseline; gap: 7px; border: 0; border-bottom: 1px solid transparent; background: transparent; padding: 4px 0; font-family: inherit; color: var(--dim); cursor: pointer; }
        .planilla-obras .planilla-pie button[aria-pressed="true"] { border-bottom-color: currentColor; color: var(--text); }
        .planilla-obras .planilla-pie strong { font-size: 18px; font-weight: 300; font-variant-numeric: tabular-nums; }
        .planilla-obras .planilla-pie span { font-size: 11px; font-weight: 500; letter-spacing: .14em; text-transform: uppercase; }
        @media (max-width: 1100px) {
          .planilla-obras .planilla-workspace.con-detalle { grid-template-columns: minmax(0, 1fr); }
          .planilla-obras .planilla-detalle { grid-row: 1; max-height: 48vh; }
        }
        @media (max-width: 760px) {
          .planilla-obras .planilla-celda-fija { position: static !important; }
          .planilla-obras .planilla-material-head { left: auto !important; }
        }
        .planilla-obras .planilla-cabecera-obras th { background-color: var(--panel-solid); background-clip: padding-box; }
        .planilla-obras .planilla-cabecera-obras { filter: drop-shadow(0 7px 8px rgba(15,23,42,.10)); }
        .planilla-obras .planilla-senales > * { flex: 0 1 auto; }

        /* El recuadro violeta es un boton. Sin animacion: se probo con hover,
           sombra y un latido, y con 4.599 celdas en pantalla el navegador tiene
           que sostener una capa de GPU por celda y la tabla se arrastra. */
        .planilla-obras .celda-definir { display: block; border-radius: 5px; }
        .planilla-obras .celda-definir:focus-visible { outline: none; }
        .planilla-obras .celda-definir:focus-visible .celda-calor { outline: 2px solid ${C.violet}; outline-offset: 1px; }
        @media (hover: hover) {
          .planilla-obras .planilla-ficha { opacity: .2; }
          .planilla-obras .planilla-fila:hover .planilla-ficha { opacity: 1; }
        }
        @media (max-width: 760px) {
          .planilla-obras .planilla-filtros { flex-wrap: wrap; overflow-x: visible; }
          .planilla-obras .planilla-filtros > * { flex: 1 1 145px; }
          .planilla-obras .planilla-filtros .planilla-buscador { flex-basis: 100%; }
          .planilla-obras .planilla-filtros > select:first-child { flex: 0 0 92px; }
          .planilla-obras .planilla-filtros > select:nth-child(2) { flex: 1 1 180px; }
          .planilla-obras .planilla-senales > * { flex: 1 1 132px; min-width: 0 !important; }
          .planilla-obras .planilla-origenes { margin-inline: -2px; }
        }
        @media (prefers-reduced-motion: reduce) {
          .planilla-obras *, .planilla-obras *::before, .planilla-obras *::after { scroll-behavior: auto !important; transition-duration: .01ms !important; animation-duration: .01ms !important; animation-iteration-count: 1 !important; }
        }

        .planilla-obras .planilla-central .planilla-senales > div { min-width: 0 !important; padding: 2px 24px !important; border: 0 !important; border-left: 1px solid var(--border) !important; border-radius: 0 !important; background: transparent !important; align-items: flex-start !important; }
        .planilla-obras .planilla-central .planilla-senales > div:first-child { padding-left: 0 !important; border-left: 0 !important; }
        .planilla-obras .planilla-central .planilla-senales > div > span:first-child { background: transparent !important; color: var(--dim) !important; }
        .planilla-obras .planilla-central .planilla-senales > div > span:last-child { gap: 10px !important; }
        .planilla-obras .planilla-central .planilla-senales strong { font-family: inherit !important; font-size: 32px !important; font-weight: 300 !important; font-variant-numeric: tabular-nums; letter-spacing: -.01em; }
        .planilla-obras .planilla-central .planilla-senales > div > span:last-child > span { font-size: 11px !important; font-weight: 500 !important; line-height: 1.4; letter-spacing: .2em; text-transform: uppercase; white-space: normal !important; }
        .planilla-obras .planilla-command .az-buscar > input { padding-right: 24px; }
        @media (max-width: 899px) {
          .planilla-obras .planilla-central .planilla-senales > div:nth-child(odd) { padding-left: 0 !important; border-left: 0 !important; }
          .planilla-obras .planilla-central .planilla-senales strong { font-size: 26px !important; }
        }
      `}</style>

      {/* Encabezado con el mismo lenguaje que el resto de Compras. Va con
          estilos en línea porque esta planilla también se abre desde Materiales.
          Sin KPIs arriba: los conteos por estado van en el pie de la tabla. */}
      <section className="planilla-central" hidden={foco} style={{ display: foco ? "none" : "grid", gap: 4 }}>
        <div className="az-rotulo">{onPedir ? "Compras · Planificar" : "Materiales"}</div>
        <h2 className="az-subtitulo" style={{ margin: 0 }}>
          Planilla por <span>obra</span>
        </h2>
        <p className="az-texto" style={{ margin: 0 }}>
          {datos
            ? <>{linea} · {obraSeleccionada ? obraSeleccionada.codigo : `${datos.obras.length} obras activas`} · {resumenFoco.materiales} materiales</>
            : "Materiales y obras en una sola tabla"}
        </p>
      </section>

      {obraSeleccionada?.opcionesPendientes ? (
        <section style={{ ...panel, display: "flex", alignItems: "center", gap: 10, padding: "10px 12px", borderColor: C.violetB }}>
          <span style={{ width: 30, height: 30, flexShrink: 0, display: "grid", placeItems: "center", borderRadius: 3, background: C.violetL, color: C.violet }}>
            <CircleAlert size={16} />
          </span>
          <div style={{ minWidth: 0, flex: 1 }}>
            <div style={{ color: C.text, fontSize: 13, fontWeight: 600 }}>
              {obraSeleccionada.opcionesPendientes} {obraSeleccionada.opcionesPendientes === 1 ? "material se elige" : "materiales se eligen"} barco por barco
            </div>
            <div style={{ marginTop: 2, color: C.dim, fontSize: 11.5, fontWeight: 400 }}>
              Elegilo en la columna “Producto para esta obra”. La compra y el aviso a pañol usarán ese producto, no el requisito genérico.
            </div>
          </div>
          <button
            type="button"
            onClick={() => setSoloSinOpcion((actual) => !actual)}
            style={{ ...control, flexShrink: 0, display: "inline-flex", alignItems: "center", gap: 6, borderColor: C.violetB, background: soloSinOpcion ? C.violet : "transparent", color: soloSinOpcion ? "#fff" : C.violet }}
          >
            <CircleAlert size={13} /> {soloSinOpcion ? "Ver todos" : "Resolver ahora"}
          </button>
        </section>
      ) : null}

      {datos && !datos.matrizMateriales ? (
        <div style={{ ...panel, display: "flex", alignItems: "flex-start", gap: 10, padding: "11px 13px", borderColor: C.cyanB, background: C.cyanL }}>
          <AlertTriangle size={16} color={C.cyan} style={{ marginTop: 1, flexShrink: 0 }} />
          <div>
            <div style={{ color: C.cyan, fontSize: 12.5, fontWeight: 700 }}>{linea} todavía no tiene lista matriz</div>
            <div style={{ marginTop: 2, color: C.muted, fontSize: 11.5, fontWeight: 600 }}>
              Sólo pueden aparecer movimientos históricos. Configurá la línea en Materiales para que todas sus obras nazcan con pendientes.
            </div>
          </div>
        </div>
      ) : null}

      <section
        className="planilla-command"
        style={{
          border: `1px solid ${C.border}`,
          borderRadius: 3,
          position: "relative",
          zIndex: 4,
          padding: 9,
          display: "grid",
          gap: 8,
          background: "transparent",
        }}
      >
        <div className="planilla-filtros">
        <select
          value={linea}
          onChange={(event) => cambiarLinea(event.target.value)}
          aria-label="Línea de producción"
          title="Línea de producción"
          style={{ ...control, borderRadius: 3, minWidth: 82, borderColor: C.blueB, background: C.blueL, color: C.blue, fontWeight: 500 }}
        >
          {(datos?.lineasDisponibles ?? [linea]).map((item) => <option key={item} value={item}>{item}</option>)}
        </select>
        <select
          value={obraFoco}
          onChange={(event) => cambiarObra(event.target.value)}
          aria-label="Obra visible"
          title="Elegí una obra para verla en detalle"
          style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent", minWidth: 190 }}
        >
          <option value="">Todas las obras · vista general</option>
          {(datos?.obras ?? []).map((obra) => (
            <option key={obra.id} value={obra.id}>{obra.codigo} · {obra.porPedir ?? obra.pendientes} por pedir</option>
          ))}
        </select>
        <button
          type="button"
          onClick={() => setSelectorObrasAvisoAbierto((current) => !current)}
          title={obrasAvisoSeleccionadas.length
            ? `Obras: ${obrasAvisoSeleccionadas.map((obra) => obra.codigo).join(", ")}`
            : "Elegí para qué obras es el pedido"}
          style={{
            ...control, borderRadius: 3, fontWeight: 500,
            minWidth: 152,
            display: "inline-flex",
            alignItems: "center",
            justifyContent: "space-between",
            gap: 8,
            borderColor: obrasAvisoSeleccionadas.length ? C.greenB : C.border2,
            background: obrasAvisoSeleccionadas.length ? "var(--green-soft)" : "var(--panel-solid)",
            color: obrasAvisoSeleccionadas.length ? C.green : C.text,
          }}
        >
          <span style={{ display: "inline-flex", alignItems: "center", gap: 7 }}>
            <Building2 size={14} />
            Obras del pedido · {obrasAvisoSeleccionadas.length || "elegir"}
          </span>
          <ChevronDown size={13} style={{ transform: selectorObrasAvisoAbierto ? "rotate(180deg)" : "none", transition: "transform .15s" }} />
        </button>
        <label className="planilla-buscador az-buscar" style={{ minWidth: 240 }}>
          <Search size={15} />
          <input
            ref={buscadorRef}
            value={busqueda}
            onChange={(event) => setBusqueda(event.target.value)}
            placeholder="Buscar material, código, rubro o proveedor…"
          />
          {busqueda ? (
            <button type="button" onClick={() => { setBusqueda(""); buscadorRef.current?.focus(); }} aria-label="Limpiar búsqueda" style={{ border: "none", background: "transparent", color: C.dim, cursor: "pointer", display: "flex", padding: 0, position: "absolute", right: 0, top: "50%", transform: "translateY(-50%)" }}>
              <X size={13} />
            </button>
          ) : null}
        </label>
        <button type="button" aria-expanded={filtrosAbiertos} onClick={() => setFiltrosAbiertos(actual => !actual)} style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent", display: "inline-flex", alignItems: "center", justifyContent: "center", gap: 6, borderColor: cantidadFiltrosActivos ? C.blueB : C.border2, color: cantidadFiltrosActivos ? C.blue : C.text }}>
          <Filter size={14} /> Filtros{cantidadFiltrosActivos ? ` · ${cantidadFiltrosActivos}` : ""}
          <ChevronDown size={13} style={{ transform: filtrosAbiertos ? "rotate(180deg)" : "none", transition: "transform .15s" }} />
        </button>
        <button type="button" aria-expanded={vistaAbierta} onClick={() => setVistaAbierta(actual => !actual)} style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent", display: "inline-flex", alignItems: "center", justifyContent: "center", gap: 6, color: vistaAbierta ? C.blue : C.text }}>
          <Settings2 size={14} /> Vista
        </button>
        {!isMobile ? (
          <button type="button" onClick={() => setFoco((actual) => !actual)} aria-pressed={foco} aria-label="Modo foco"
            title={foco ? "Volver a mostrar el menú y el encabezado" : "Plegar el menú y el encabezado para ver más filas"}
            style={{ ...control, background: foco ? C.blueL : "transparent", color: foco ? C.blue : C.text, borderColor: foco ? C.blueB : C.border2, display: "grid", placeItems: "center", flex: "0 0 auto" }}>
            {foco ? <Minimize2 size={14} /> : <Maximize2 size={14} />}
          </button>
        ) : null}
        <button type="button" onClick={() => cargar(linea, { refrescar: true })} disabled={cargando} aria-label="Actualizar" title="Actualizar datos" style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent", display: "grid", placeItems: "center", flex: "0 0 auto" }}>
          {cargando ? <LoaderCircle size={14} className="spin" /> : <RotateCcw size={14} />}
        </button>
        </div>

        {filtrosAbiertos ? <>
        <div className="planilla-filtros planilla-filtros-secundarios" style={{ paddingTop: 8, borderTop: `1px solid ${C.border}` }}>
        <select value={agrupar} onChange={(event) => setAgrupar(event.target.value)} style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent" }}>
          {AGRUPACIONES.map((item) => <option key={item.valor} value={item.valor}>{item.etiqueta}</option>)}
        </select>
        <button
          type="button"
          onClick={() => setSoloPendientes((current) => !current)}
          style={{ ...control, borderRadius: 3, fontWeight: 500, borderColor: soloPendientes ? C.blueB : C.border2, background: soloPendientes ? C.blueL : "var(--panel-solid)", color: soloPendientes ? C.blue : C.text }}
        >
          {soloPendientes ? "Sólo pendientes" : "Todos los materiales"}
        </button>
        {obraSeleccionada ? (
          <button
            type="button"
            onClick={() => setSoloSinOpcion((current) => !current)}
            aria-pressed={soloSinOpcion}
            title="Mostrar únicamente requisitos matriz sin producto concreto elegido"
            style={{
              ...control, borderRadius: 3, fontWeight: 500,
              display: "inline-flex",
              alignItems: "center",
              gap: 6,
              borderColor: soloSinOpcion ? "var(--cyan)" : C.cyanB,
              background: soloSinOpcion ? "color-mix(in srgb, var(--cyan) 16%, transparent)" : C.cyanL,
              color: C.cyan,
            }}
          >
            <CircleAlert size={14} />
            Sin producto · {obraSeleccionada.opcionesPendientes || 0}
          </button>
        ) : null}
        <div style={{ marginLeft: "auto", display: "flex", gap: 7 }}>
          <button type="button" onClick={exportar} disabled={!datos || exportando} title="Descargar Excel con resumen, vista por obra y detalle" style={{ ...control, borderRadius: 3, fontWeight: 500, background: "transparent", display: "inline-flex", alignItems: "center", justifyContent: "center", gap: 6, opacity: exportando ? .65 : 1 }}>
            {exportando ? <LoaderCircle size={14} className="spin" /> : <Download size={14} />} {exportando ? "Armando…" : "Excel"}
          </button>
        </div>
        </div>

        <div className="planilla-origenes" aria-label="Filtrar por origen del material" style={{ display: "flex", alignItems: "center", gap: 6, overflowX: "auto", paddingTop: 8, borderTop: `1px solid ${C.border}`, scrollbarWidth: "thin" }}>
          <span className="az-rotulo" style={{ flexShrink: 0, padding: "0 4px" }}>Origen</span>
          {ORIGENES.map((item) => {
            const activa = origenFiltro === item.valor;
            const meta = item.valor === "todos" ? { color: C.text, fondo: "var(--panel-2)", borde: C.border2 } : ORIGEN_TONOS[item.valor];
            const Icon = item.icono;
            return (
              <MotionButton
                layout
                key={item.valor}
                type="button"
                onClick={() => setOrigenFiltro(item.valor)}
                title={item.ayuda}
                aria-pressed={activa}
                whileTap={reducirMovimiento ? undefined : { scale: 0.97 }}
                style={{
                  position: "relative",
                  flexShrink: 0,
                  display: "inline-flex",
                  alignItems: "center",
                  gap: 6,
                  minHeight: 32,
                  border: `1px solid ${activa ? meta.borde : C.border}`,
                  background: activa ? meta.fondo : "transparent",
                  color: activa ? meta.color : C.dim,
                  borderRadius: 3,
                  padding: "5px 8px",
                  cursor: "pointer",
                  fontFamily: C.sans,
                  fontSize: 10.5,
                  fontWeight: activa ? 500 : 400,
                  transition: "border-color .18s ease, color .18s ease, background .18s ease",
                }}
              >
                <Icon size={12} />
                {item.etiqueta}
                <span style={{ minWidth: 19, borderRadius: 999, padding: "2px 5px", textAlign: "center", background: activa ? "color-mix(in srgb, currentColor 12%, transparent)" : "var(--panel-2)", color: "currentColor", fontFamily: C.mono, fontSize: 9, fontWeight: 500 }}>
                  {conteoOrigen[item.valor] || 0}
                </span>
                {activa ? (
                  <MotionI layoutId="planilla-origen-activo" style={{ position: "absolute", left: 8, right: 8, bottom: -1, height: 2, borderRadius: 999, background: meta.color }} />
                ) : null}
              </MotionButton>
            );
          })}
          <span style={{ marginLeft: "auto", flexShrink: 0, color: C.dim, fontSize: 10.5, fontWeight: 500 }}>{filasVisibles.length} visibles</span>
        </div>
        </> : null}
      </section>

      {selectorObrasAvisoAbierto ? (
        <section style={{ ...panel, padding: 12, borderColor: C.greenB, background: "linear-gradient(120deg, var(--panel-solid), var(--green-soft))", display: "grid", gap: 10 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
            <div style={{ minWidth: 210, flex: 1 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 7, color: C.text, fontSize: 12.5, fontWeight: 700 }}>
                <Building2 size={15} color={C.green} /> Obras del pedido
              </div>
              <div style={{ marginTop: 3, color: C.dim, fontSize: 11.5, fontWeight: 600 }}>
                Se arma un pedido por obra, cada uno con lo que le falta a ese barco. Es independiente de la obra que estás mirando.
              </div>
            </div>
            <button type="button" onClick={() => setObrasAviso(new Set((datos?.obras ?? []).map((obra) => obra.id)))} style={{ ...control, padding: "6px 9px", fontSize: 11.5 }}>Marcar todas</button>
            <button type="button" onClick={() => setObrasAviso(new Set())} style={{ ...control, padding: "6px 9px", fontSize: 11.5, color: C.dim }}>Limpiar</button>
            <button type="button" onClick={() => setSelectorObrasAvisoAbierto(false)} style={{ ...control, padding: "6px 9px", fontSize: 11.5 }}>Listo</button>
          </div>
          <div style={{ display: "grid", gridTemplateColumns: `repeat(auto-fit, minmax(${isMobile ? 118 : 132}px, 1fr))`, gap: 7 }}>
            {(datos?.obras ?? []).map((obra) => {
              const activa = obrasAviso.has(obra.id);
              return (
                <button
                  key={obra.id}
                  type="button"
                  onClick={() => alternarObraAviso(obra.id)}
                  style={{
                    border: `1px solid ${activa ? C.greenB : C.border}`,
                    background: activa ? "var(--green-soft)" : "var(--panel-2)",
                    color: activa ? C.green : C.text,
                    borderRadius: 9,
                    padding: "8px 9px",
                    cursor: "pointer",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    gap: 8,
                    fontFamily: C.sans,
                  }}
                >
                  <span style={{ fontSize: 12, fontWeight: 700 }}>{obra.codigo}</span>
                  <span style={{ display: "inline-flex", alignItems: "center", justifyContent: "center", width: 18, height: 18, borderRadius: 6, border: `1px solid ${activa ? C.greenB : C.border2}`, background: activa ? C.green : "transparent", color: activa ? "#fff" : C.dim }}>
                    {activa ? <Check size={12} strokeWidth={3} /> : null}
                  </span>
                </button>
              );
            })}
          </div>
        </section>
      ) : obrasAvisoSeleccionadas.length ? (
        <div style={{ display: "flex", alignItems: "center", gap: 7, flexWrap: "wrap", padding: "0 3px" }}>
          <span style={{ color: C.dim, fontSize: 10.5, fontWeight: 700, textTransform: "uppercase", letterSpacing: 0.55 }}>Obras del pedido</span>
          {obrasAvisoSeleccionadas.map((obra) => (
            <button key={obra.id} type="button" onClick={() => alternarObraAviso(obra.id)} title="Quitar del pedido" style={{ border: `1px solid ${C.greenB}`, background: "var(--green-soft)", color: C.green, borderRadius: 999, padding: "4px 8px", cursor: "pointer", fontFamily: C.sans, fontSize: 11, fontWeight: 700 }}>
              {obra.codigo} ×
            </button>
          ))}
          <button type="button" onClick={() => setSelectorObrasAvisoAbierto(true)} style={{ border: "none", background: "transparent", color: C.blue, cursor: "pointer", fontFamily: C.sans, fontSize: 11.5, fontWeight: 700 }}>+ sumar obra</button>
        </div>
      ) : null}

      {error ? (
        <div style={{ ...panel, borderColor: C.redB, background: C.redL, padding: "11px 14px", fontSize: 12.5, color: C.red, fontWeight: 650 }}>{error}</div>
      ) : null}

      {vistaAbierta ? <PlanillaHerramientas key={profile?.id || "local"} usuario={profile?.id}
        config={{ linea, obraFoco, busqueda, agrupar, vista, origenFiltro, soloPendientes, soloSinOpcion }} onApply={aplicarVista}
        densidad={densidad} onDensidad={setDensidad} anchoMaterial={anchoMaterial} onAnchoMaterial={setAnchoMaterial}
        anchoObra={anchoObra} onAnchoObra={setAnchoObra} cantidad={filasVisibles.length} /> : null}

      {cargando && !datos ? (
        <Cargando texto={`Armando la planilla de ${linea}…`} />
      ) : !grupos.length ? (
        <div style={{ ...panel, padding: 36, textAlign: "center" }}>
          <CheckCircle2 size={22} color={soloPendientes ? C.green : C.dim} style={{ marginBottom: 8 }} />
          <div style={{ color: C.text, fontSize: 13, fontWeight: 700 }}>
            {soloSinOpcion
              ? `${obraSeleccionada?.codigo || "La obra"} no tiene productos matriz sin definir con estos filtros`
              : origenFiltro !== "todos"
              ? `No hay materiales ${ORIGENES.find((item) => item.valor === origenFiltro)?.etiqueta.toLowerCase()} con estos filtros`
              : soloPendientes ? "No hay pendientes con estos filtros" : `No hay materiales que coincidan en ${linea}`}
          </div>
          {soloPendientes || soloSinOpcion ? (
            <button type="button" onClick={() => { setSoloPendientes(false); setSoloSinOpcion(false); }} style={{ marginTop: 10, border: "none", background: "transparent", color: C.blue, fontFamily: C.sans, fontSize: 12, fontWeight: 700, cursor: "pointer" }}>
              Quitar filtros operativos
            </button>
          ) : null}
        </div>
      ) : (
        <div className={`planilla-workspace${filaDetalle ? " con-detalle" : ""}`}>
        <div onScroll={manejarScrollPlanilla} role="region" aria-label="Planilla de materiales por obra, desplazable" tabIndex={0} ref={tablaRef} className="planilla-tabla-wrap" style={{ ...panel, overflow: "auto", maxHeight: isMobile ? "72vh" : altoTabla || "calc(100vh - 250px)", minWidth: 0, position: "relative", scrollbarWidth: "thin", scrollPaddingTop: 52 }}>
          <table style={{ borderCollapse: "separate", borderSpacing: 0, tableLayout: "fixed", width: "100%", minWidth: obraSeleccionada ? anchoMaterial + 800 : anchoMaterial + 142 + obrasVisibles.length * anchoObra, fontFamily: C.sans }}>
            <colgroup><col style={{ width: anchoMaterial }} />{obraSeleccionada ? <><col style={{ width: 230 }} />{Array.from({ length: 6 }, (_, i) => <col key={i} style={{ width: 95 }} />)}</> : <><col style={{ width: 68 }} /><col style={{ width: 74 }} />{obrasVisibles.map(obra => <col key={obra.id} style={{ width: anchoObra }} />)}</>}</colgroup>
            <thead className="planilla-cabecera-obras">
              <tr>
                <th className="planilla-material-head" scope="col" style={{ ...th, ...colFija, textAlign: "left", zIndex: 14, paddingLeft: 12 }}>Material</th>
                {obraSeleccionada ? (
                  <>
                    <th style={{ ...th, minWidth: 230, color: C.blue }}>
                      <div>{origenFiltro === "secundario" ? "Circuito" : "Producto para esta obra"}</div>
                      <div style={{ marginTop: 2, color: C.dim, fontSize: 8.5, fontWeight: 650, letterSpacing: 0, textTransform: "none" }}>{obraSeleccionada.codigo}</div>
                    </th>
                    <th style={{ ...th, minWidth: 82 }}>{origenFiltro === "secundario" ? "Plan" : "Necesita"}</th>
                    <th style={{ ...th, minWidth: 82 }}>{origenFiltro === "secundario" ? "Consumido" : "Entregado"}</th>
                    <th style={{ ...th, minWidth: 82 }}>{origenFiltro === "secundario" ? "Restante" : "En pañol"}</th>
                    <th style={{ ...th, minWidth: 82 }}>{origenFiltro === "secundario" ? "Precio unit." : "Faltante"}</th>
                    <th style={{ ...th, minWidth: 54 }} title={origenFiltro === "secundario" ? "Costo planificado de este material en la obra" : "Lo que el pañol tiene sin obra asignada: sirve para cualquier barco."}>{origenFiltro === "secundario" ? "Costo" : "Libre"}</th>
                    <th style={{ ...th, minWidth: 92, color: origenFiltro === "secundario" ? C.violet : C.red }}>{origenFiltro === "secundario" ? "Estado" : "A comprar"}</th>
                  </>
                ) : (
                  <>
                    <th style={{ ...th, minWidth: 54 }} title="Lo que el pañol tiene sin obra asignada: sirve para cualquier barco.">Libre</th>
                    <th style={{ ...th, minWidth: 62, color: C.red }} title="Lo que falta para toda la línea, descontando lo que el pañol ya tiene libre.">Comprar</th>
                    {obrasVisibles.map((obra) => (
                      <th key={obra.id} scope="col" style={{ ...th, letterSpacing: "0.04em" }}>
                        <div style={{ color: C.text, fontSize: 12.5, fontWeight: 500 }}>{obra.codigo}</div>
                        <div style={{ marginTop: 2, color: obra.porPedir ? C.red : C.dim, fontSize: 10, fontWeight: 400, letterSpacing: 0, textTransform: "none" }}>
                          {obra.porPedir ? `${obra.porPedir} por pedir` : "nada por pedir"}
                        </div>
                      </th>
                    ))}
                  </>
                )}
              </tr>
            </thead>
            <tbody>
              {gruposRenderizados.flatMap((grupo) => {
                const cerrado = gruposCerrados.has(grupo.nombre);
                const filasOperativas = grupo.filas.filter((fila) => !fila.secundario);
                const todosPuestos = filasOperativas.length > 0 && filasOperativas.every((fila) => elegidos.has(fila.id));
                const cabecera = (
                  <tr key={`g-${grupo.nombre}`}>
                    <td colSpan={columnas} style={{ background: "var(--panel-2)", borderBottom: `1px solid ${C.border}`, padding: 0 }}>
                      <div style={{ position: "sticky", left: 0, display: "flex", alignItems: "center", gap: 9, padding: "9px 13px", width: "max-content", maxWidth: "100vw" }}>
                        <input type="checkbox" className="planilla-check" checked={todosPuestos} disabled={!filasOperativas.length} onChange={() => alternarGrupo(grupo)} title={filasOperativas.length ? "Elegir todo el grupo" : "Circuito informativo: no genera acciones de Pañol"} style={{ accentColor: C.blue, width: 18, height: 18, cursor: filasOperativas.length ? "pointer" : "not-allowed", opacity: filasOperativas.length ? 1 : .35, flexShrink: 0 }} />
                        <button type="button" onClick={() => alternarCerrado(grupo.nombre)} style={{ flex: 1, textAlign: "left", border: "none", background: "transparent", cursor: "pointer", padding: 0, fontFamily: C.sans }}>
                          <span style={{ display: "inline-flex", alignItems: "center", gap: 6, color: grupo.sinProveedor ? C.red : C.text, fontSize: 11, fontWeight: 500, letterSpacing: "0.16em", textTransform: "uppercase" }}>
                            <ChevronDown size={13} style={{ transform: cerrado ? "rotate(-90deg)" : "none", transition: "transform .16s ease" }} />
                            {grupo.nombre}
                          </span>
                          <span style={{ color: C.dim, fontSize: 11.5, fontWeight: 400, marginLeft: 10 }}>
                            {grupo.filas.length}{grupo.secundarios === grupo.filas.length ? " · circuito productivo" : grupo.aComprar ? <> · <b style={{ color: C.red, fontWeight: 500 }}>{grupo.aComprar} a comprar</b></> : ""}
                          </span>
                        </button>
                      </div>
                    </td>
                  </tr>
                );
                if (cerrado) return [cabecera];
                return [cabecera, ...grupo.filasRenderizadas.map((fila) => {
                  const puesto = elegidos.has(fila.id);
                  const celdaFoco = obraSeleccionada ? fila.porObra[obraSeleccionada.id] : null;
                  const aComprar = cantidadComprar(fila);
                  const requisitoMaterial = celdaFoco ? catalogoPorId.get(celdaFoco.requisitoId) || null : null;
                  const productoMaterial = celdaFoco?.productoMaterialId ? catalogoPorId.get(celdaFoco.productoMaterialId) || null : null;
                  const origenesBase = celdaFoco?.origenes?.length ? celdaFoco.origenes : (fila.origenes || ["fuera_matriz"]);
                  // En la vista general se conserva el requisito de matriz. Al
                  // entrar a una obra ya definida, la fila representa el SKU
                  // concreto y deja de rotularse como "Matriz".
                  const origenesFila = celdaFoco?.productoDefinido
                    ? ["producto", ...origenesBase.filter((origen) => origen !== "matriz")]
                    : origenesBase;
                  const origenPrincipal = ["secundario", "producto", "matriz", "opcional", "adicional", "panol", "fuera_matriz"].find((origen) => origenesFila.includes(origen)) || "fuera_matriz";
                  const origenTono = ORIGEN_TONOS[origenPrincipal];
                  const nombreVisible = productoMaterial?.descripcion || requisitoMaterial?.descripcion || fila.descripcion;
                  const codigoVisible = productoMaterial?.codigo || requisitoMaterial?.codigo || fila.codigo;
                  const configuracionRow = celdaFoco ? {
                    id: `${obraSeleccionada?.id || "obra"}:${celdaFoco.requisitoId || fila.id}`,
                    requisitoMaterialId: celdaFoco.requisitoId || fila.requisitoId || fila.id,
                    materialId: celdaFoco.requisitoId || fila.requisitoId || fila.id,
                    productoMaterialId: celdaFoco.productoMaterialId || null,
                    producto: productoMaterial,
                    productoEstandar: celdaFoco.productoEstandar === true,
                    esRequisito: celdaFoco.requiereProductoConcreto === true,
                    especificaciones: celdaFoco.especificaciones || {},
                    descripcion: nombreVisible,
                    codigo: codigoVisible,
                    cantidad: celdaFoco.requerido,
                    unidad: fila.unidad,
                    proveedor: fila.proveedor,
                    rubro: fila.rubro,
                    source: "matriz",
                    snapshotId: celdaFoco.snapshotId,
                    configuracionSnapshotId: celdaFoco.configuracionSnapshotId,
                  } : null;
                  const productosDirectos = celdaFoco?.requiereProductoConcreto
                    ? [...new Map([
                      ...(compatiblesPorRequisito.get(celdaFoco.requisitoId) || [])
                        .map((link) => catalogoPorId.get(link.producto_material_id))
                        .filter(Boolean),
                      ...(productoMaterial ? [productoMaterial] : []),
                    ].map((producto) => [producto.id, producto])).values()]
                      .sort((a, b) => String(a.descripcion || "").localeCompare(String(b.descripcion || ""), "es"))
                    : [];
                  return (
                    <tr
                      key={fila.id}
                      className="planilla-fila"
                      tabIndex={0}
                      aria-selected={puesto}
                      onClick={() => { if (!fila.secundario) alternarFila(fila.id); }}
                      onKeyDown={(event) => {
                        if (fila.secundario) return;
                        if (event.target !== event.currentTarget) return;
                        if (event.key === "Enter" || event.key === " ") {
                          event.preventDefault();
                          alternarFila(fila.id);
                        }
                      }}
                      style={{ background: puesto ? C.blueL : fila.secundario ? "color-mix(in srgb, var(--panel-2) 72%, transparent)" : "transparent", cursor: fila.secundario ? "default" : "pointer" }}
                    >
                      <td className="planilla-celda-fija" style={{ ...colFija, background: puesto ? C.blueL : "var(--panel-solid)", padding: "8px 12px 8px 13px", maxWidth: 414, borderBottom: `1px solid ${C.border}` }}>
                        <div style={{ display: "flex", alignItems: "center", gap: 11 }}>
                          <input type="checkbox" className="planilla-check" checked={puesto} disabled={fila.secundario} onClick={event => event.stopPropagation()} onChange={() => alternarFila(fila.id)} aria-label={fila.secundario ? `${nombreVisible}: material de producción, costo y consumo` : `Seleccionar ${nombreVisible}`} style={{ accentColor: C.blue, width: 17, height: 17, cursor: fila.secundario ? "not-allowed" : "pointer", opacity: fila.secundario ? .32 : 1, flexShrink: 0 }} />
                          {fila.imagenUrl ? (
                            <button
                              type="button"
                              className="planilla-thumb"
                              onClick={(event) => abrirImagen(event, fila)}
                              title="Ver foto del material"
                              aria-label={`Ver foto de ${fila.descripcion}`}
                              style={{
                                width: 40,
                                height: 40,
                                padding: 0,
                                borderRadius: 3,
                                overflow: "hidden",
                                border: `1px solid ${C.border}`,
                                background: "#fff",
                                cursor: "zoom-in",
                                flexShrink: 0,
                              }}
                            >
                              <img src={fila.imagenUrl} alt="" loading="lazy" style={{ width: "100%", height: "100%", objectFit: "cover", display: "block" }} />
                            </button>
                          ) : (
                            <span style={{
                              width: 40,
                              height: 40,
                              borderRadius: 3,
                              display: "grid",
                              placeItems: "center",
                              color: C.border2,
                              border: `1px solid ${C.border}`,
                              background: "var(--panel-2)",
                              flexShrink: 0,
                            }}>
                              <Package size={13} />
                            </span>
                          )}
                          <div style={{ minWidth: 0, flex: 1 }}>
                            <button type="button" className="planilla-nombre" title={fila.secundario ? "Material de producción: costo y consumo" : `Ver detalle de ${nombreVisible}`} onClick={event => { if (!fila.secundario) abrirDetalle(event, fila); }}>{nombreVisible}</button>
                            <div style={{ marginTop: 3, color: C.dim, fontSize: 12, fontWeight: 400, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>
                              {[codigoVisible, fila.unidad, agrupar === "rubro" ? (fila.proveedor || "sin proveedor") : fila.rubro].filter(Boolean).join(" · ")}
                            </div>
                            <div className="planilla-origen-fila" style={{ display: celdaFoco?.avisoPendiente || origenesFila.some((origen) => origen !== "matriz" && origen !== "producto") ? "flex" : "none", alignItems: "center", gap: 4, flexWrap: "wrap", marginTop: 4 }}>
                              {/* "Matriz" es lo normal: sólo se marca lo que se sale de eso. */}
                              {origenesFila.filter((origen) => origen !== "matriz" && origen !== "producto").map((origen) => <OrigenBadge key={origen} origen={origen} compacto />)}
                              {celdaFoco?.avisoPendiente ? (
                                <span style={{ border: `1px solid ${C.greenB}`, background: "var(--green-soft)", color: C.green, borderRadius: 999, padding: "2px 6px", fontSize: 9, fontWeight: 700 }}>Aviso abierto</span>
                              ) : null}
                            </div>
                          </div>
                          {!fila.secundario ? (
                            <button type="button" className="planilla-ficha" onClick={(event) => abrirFicha(event, celdaFoco?.requisitoId || fila.id)} title="Abrir ficha del catálogo" aria-label={`Abrir la ficha de ${nombreVisible}`} style={{ flexShrink: 0, display: "inline-flex", alignItems: "center", justifyContent: "center", width: 26, height: 26, borderRadius: 4, cursor: "pointer", border: `1px solid ${C.border2}`, background: "var(--panel-2)", color: C.dim }}>
                              <SquarePen size={12} />
                            </button>
                          ) : null}
                        </div>
                      </td>

                      {obraSeleccionada ? (fila.secundario ? (
                        <>
                          <td style={{ padding: 8, borderLeft: `1px solid ${C.border}`, verticalAlign: "middle" }}>
                            <div style={{ color: origenTono.color, fontSize: 11, fontWeight: 750 }}>
                              {fila.circuito === "laminacion" ? "Circuito de Laminación" : "Consumo de Maderas"}
                            </div>
                            <div style={{ marginTop: 3, color: C.dim, fontSize: 9.5, fontWeight: 650, lineHeight: 1.3 }}>
                              No genera compras ni avisos en Pañol.
                            </div>
                            {fila.circuito === "maderas" && fila.referenciaMaderasObraId === obraSeleccionada.id ? (
                              <div style={{ marginTop: 4, color: C.violet, fontSize: 9.5, fontWeight: 750 }}>
                                Referencia de costo por barco
                              </div>
                            ) : null}
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            {celdaFoco?.soloConsumo ? <span style={{ color: C.dim, fontSize: 10 }}>Sin matriz</span> : <EstadoNumero value={celdaFoco?.requerido} suffix={fila.unidad} />}
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }} title="Cantidad retirada para esta obra">
                            <EstadoNumero value={celdaFoco?.consumido} tone="success" />
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }} title="Cantidad planificada que todavía no fue retirada">
                            {celdaFoco?.soloConsumo ? <span style={{ color: C.dim }}>—</span> : <EstadoNumero value={celdaFoco?.restanteUso} tone="info" />}
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }} title={fila.precioInfo?.fuente || "Todavía no hay precio cargado"}>
                            <span style={{ color: fila.precioInfo ? C.text : C.cyan, fontFamily: C.mono, fontSize: 10.5, fontWeight: 700 }}>{fmtPrecioSecundario(fila.precioInfo)}</span>
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }} title="Costo planificado para esta obra">
                            <span style={{ color: C.text, fontFamily: C.mono, fontSize: 10.5, fontWeight: 700 }}>
                              {celdaFoco?.soloConsumo || !fila.precioInfo ? "—" : fmtPrecioSecundario({ ...fila.precioInfo, precio_unidad_matriz: Number(fila.precioInfo.precio_unidad_matriz || 0) * Number(celdaFoco?.requerido || 0) })}
                            </span>
                          </td>
                          <td style={{ padding: 7, textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <span style={{ display: "inline-flex", border: `1px solid ${C.violetB}`, background: C.violetL, color: C.violet, borderRadius: 999, padding: "3px 7px", fontSize: 9, fontWeight: 750 }}>Circuito propio</span>
                          </td>
                        </>
                      ) : (
                        <>
                          <td
                            onClick={(event) => event.stopPropagation()}
                            style={{
                              padding: 7,
                              borderLeft: `1px solid ${C.border}`,
                              verticalAlign: "middle",
                              background: celdaFoco?.requiereProductoConcreto && !celdaFoco.productoDefinido ? C.cyanL : "transparent",
                            }}
                          >
                            {celdaFoco?.requiereProductoConcreto ? (
                              <div style={{ display: "grid", gap: 6 }}>
                                <div style={{ display: "flex", alignItems: "center", gap: 5, color: celdaFoco.productoDefinido ? C.green : C.cyan, fontSize: 9.5, fontWeight: 750 }}>
                                  {celdaFoco.productoDefinido ? <CheckCircle2 size={11} /> : <CircleAlert size={11} />}
                                  {celdaFoco.productoDefinido ? "Producto definido" : "Falta definir producto"}
                                </div>
                                <select
                                  value={celdaFoco.productoMaterialId || ""}
                                  disabled={productoBusy === configuracionRow?.id || !productosDirectos.length}
                                  aria-label={`Producto concreto para ${nombreVisible} en ${obraSeleccionada.codigo}`}
                                  onChange={(event) => {
                                    const productoMaterialId = event.target.value;
                                    if (!productoMaterialId || productoMaterialId === celdaFoco.productoMaterialId) return;
                                    cambiarProductoObra(configuracionRow, {
                                      productoMaterialId,
                                      especificaciones: celdaFoco.especificaciones || {},
                                    });
                                  }}
                                  style={{
                                    width: "100%",
                                    minWidth: 0,
                                    border: `1px solid ${celdaFoco.productoDefinido ? C.greenB : C.cyanB}`,
                                    background: "var(--panel-solid)",
                                    color: celdaFoco.productoDefinido ? C.text : C.cyan,
                                    borderRadius: 8,
                                    padding: "7px 8px",
                                    fontFamily: C.sans,
                                    fontSize: 10.5,
                                    fontWeight: 700,
                                    cursor: productoBusy === configuracionRow?.id ? "wait" : "pointer",
                                  }}
                                >
                                  <option value="" disabled>{productosDirectos.length ? "Elegir producto…" : "Sin productos vinculados"}</option>
                                  {productosDirectos.map((producto) => (
                                    <option key={producto.id} value={producto.id}>{producto.descripcion}{producto.codigo ? ` · ${producto.codigo}` : ""}</option>
                                  ))}
                                </select>
                                <ProductoAsignadoControl
                                  row={configuracionRow}
                                  materiales={datos?.catalogo ?? []}
                                  compatibles={compatiblesPorRequisito.get(celdaFoco.requisitoId) || []}
                                  busy={productoBusy === configuracionRow?.id}
                                  obraCodigo={obraSeleccionada.codigo}
                                  linea={linea}
                                  allowLineScope={false}
                                  triggerVariant="planilla"
                                  onSave={cambiarProductoObra}
                                />
                              </div>
                            ) : (
                              <span style={{ color: C.border2 }} title="Producto directo: no hay nada que elegir">—</span>
                            )}
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <EstadoNumero value={celdaFoco?.requerido} suffix={fila.unidad} />
                            <DesgloseConfiguracion celda={celdaFoco} unidad={fila.unidad} />
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <EstadoNumero value={celdaFoco?.egresado} tone="success" />
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <EstadoNumero value={celdaFoco?.enPanol} tone="info" />
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <EstadoNumero value={celdaFoco?.pendiente} tone="danger" />
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }} title={fila.reservado ? `${mostrarNumero(fila.reservado)} ${fila.unidad} reservados a otras obras.` : "Stock libre disponible"}>
                            <EstadoNumero value={fila.enPanolLibre} />
                          </td>
                          <td style={{ padding: "7px", textAlign: "center", borderLeft: `1px solid ${C.border}` }}>
                            <EstadoNumero value={aComprar} tone="danger" />
                          </td>
                        </>
                      )) : (
                        <>
                          <td
                            style={{ padding: "6px 4px", textAlign: "center", borderBottom: `1px solid ${C.border}` }}
                            title={fila.secundario ? "No usa stock libre de Pañol" : Number(fila.reservado) > 0
                              ? `${mostrarNumero(fila.enPanolLibre)} ${fila.unidad} libres · ${mostrarNumero(fila.reservado)} apartados a otras obras`
                              : `${mostrarNumero(fila.enPanolLibre)} ${fila.unidad} libres en el pañol`}
                          >
                            <strong style={{ color: Number(fila.enPanolLibre) > 0 ? C.text : C.border2, fontSize: 14, fontWeight: 500, fontVariantNumeric: "tabular-nums" }}>{fila.secundario ? "·" : mostrarNumero(fila.enPanolLibre)}</strong>
                          </td>
                          <td
                            style={{ padding: "6px 4px", textAlign: "center", borderBottom: `1px solid ${C.border}` }}
                            title={fila.secundario ? "Circuito separado: no entra en la compra de Pañol" : aComprar > 0
                              ? `Hay que comprar ${mostrarNumero(aComprar)} ${fila.unidad}`
                              : "No hay que comprar nada de este material"}
                          >
                            {fila.secundario ? (
                              <span style={{ color: C.violet, fontSize: 9, fontWeight: 750 }}>SEC.</span>
                            ) : aComprar > 0 ? (
                              <strong style={{ color: C.red, fontSize: 15, fontWeight: 600, fontVariantNumeric: "tabular-nums" }}>{mostrarNumero(aComprar)}</strong>
                            ) : <Check size={13} color={C.green} style={{ opacity: .7 }} />}
                          </td>
                          {obrasVisibles.map((obra) => {
                            const celda = fila.porObra[obra.id];
                            const detalleConfiguracion = (celda?.configuraciones || [])
                              .map((item) => `${item.nombre}: ${item.delta > 0 ? "+" : ""}${mostrarNumero(item.delta)} ${fila.unidad}`)
                              .join(" · ");
                            return (
                              <td
                                key={obra.id}
                                style={{ padding: 2, textAlign: "center", borderLeft: `1px solid ${C.border}`, borderBottom: `1px solid ${C.border}`, verticalAlign: "middle", background: celda ? "transparent" : "color-mix(in srgb, var(--panel-2) 60%, transparent)" }}
                                title={celda
                                  ? celda.secundario
                                    ? `${obra.codigo} · ${celda.soloConsumo ? "consumido" : "plan"} ${celda.soloConsumo ? celda.consumido : celda.requerido} ${fila.unidad}${celda.soloConsumo ? "" : ` · consumido ${celda.consumido} · restante ${celda.restanteUso}`}`
                                    : `${obra.codigo} · necesita ${celda.requerido} · entregados ${celda.egresado} · esperando en pañol ${celda.enPanol} · faltan ${celda.pendiente}${detalleConfiguracion ? ` · ${detalleConfiguracion}` : ""}`
                                  : `${obra.codigo} · este barco no lleva este material`}
                              >
                                  <button
                                    type="button"
                                    aria-label={`Ver ${nombreVisible} en ${obra.codigo}${celda ? `: necesita ${celda.requerido}, entregado ${celda.egresado}, en pañol ${celda.enPanol}, faltante ${celda.pendiente}` : ": sin necesidad registrada"}`}
                                    aria-pressed={detalle?.filaId === fila.id && detalle?.obraId === obra.id}
                                    onClick={event => { if (!fila.secundario) abrirDetalle(event, fila, obra.id); }}
                                    className="planilla-celda-detalle"
                                  >
                                    <CeldaCalor celda={celda} vista={vista} />
                                  </button>
                              </td>
                            );
                          })}
                        </>
                      )}
                    </tr>
                  );
                })];
              })}
            </tbody>
          </table>
          {quedanFilas ? (
            <div style={{ display: "flex", justifyContent: "center", padding: "14px 12px 18px", background: "var(--panel-solid)", borderTop: `1px solid ${C.border}` }}>
              <button
                type="button"
                onClick={cargarMasFilas}
                style={{ display: "inline-flex", alignItems: "center", justifyContent: "center", minHeight: 36, padding: "8px 16px", border: `1px solid ${C.border}`, borderRadius: 3, background: "transparent", color: C.muted, fontFamily: C.sans, fontSize: 12, fontWeight: 500, cursor: "pointer" }}
              >
                Mostrando {cantidadRenderizada} de {filasVisibles.length} · Cargar más
              </button>
            </div>
          ) : null}
        </div>
        {filaDetalle && <PlanillaDetalle fila={filaDetalle} obra={obraDetalle} obras={datos.obras} catalogoPorId={catalogoPorId}
          onObra={obraId => setDetalle(current => ({ ...current, obraId }))} onClose={cerrarDetalle} onImagen={setFoto}
          onDefinir={() => { cambiarObra(obraDetalle.id); setBusqueda(filaDetalle.descripcion); setOrigenFiltro("todos"); setSoloPendientes(false); setSoloSinOpcion(false); setGruposCerrados(new Set()); setDetalle(null); }} />}
        </div>
      )}

      {datos && grupos.length ? (
        <nav className="planilla-pie" aria-label="Estados de la planilla">
          {VISTAS.map((item) => {
            const activa = vista === item.valor;
            const cantidad = item.valor === "todo" ? resumenFoco.materiales : resumenFoco.porEstado[item.valor] || 0;
            return (
              <button key={item.valor} type="button" aria-pressed={activa} title={item.ayuda}
                onClick={() => setVista(activa && item.valor !== "todo" ? "todo" : item.valor)}
                style={{ color: activa ? (item.color || "var(--text)") : undefined }}>
                <strong style={{ color: item.color || "var(--text)" }}>{cantidad}</strong>
                <span>{item.etiqueta}</span>
              </button>
            );
          })}
          <span style={{ marginLeft: "auto", color: C.dim, fontSize: 11, letterSpacing: 0, textTransform: "none" }}>
            <b style={{ color: C.violet, fontWeight: 600 }}>?</b> se elige por barco · <b style={{ color: C.border2, fontWeight: 600 }}>·</b> no lo lleva
          </span>
        </nav>
      ) : null}

      {foto && <PlanillaFoto fila={foto} onClose={() => setFoto(null)} />}

      <AnimatePresence>
      {seleccionados.length ? (
        <MotionDiv
          key="planilla-acciones"
          initial={reducirMovimiento ? false : { opacity: 0, y: 16, scale: 0.985 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          exit={reducirMovimiento ? { opacity: 0 } : { opacity: 0, y: 10, scale: 0.99 }}
          transition={{ duration: 0.2, ease: "easeOut" }}
          style={{
          position: "sticky",
          bottom: 12,
          zIndex: 20,
          display: "flex",
          alignItems: "center",
          gap: 10,
          flexWrap: "wrap",
          background: "var(--topbar-soft)",
          border: `1px solid ${C.blueB}`,
          borderRadius: 12,
          padding: "10px 14px",
          boxShadow: "0 12px 34px rgba(15,23,42,0.2)",
          backdropFilter: "var(--glass-filter)",
          WebkitBackdropFilter: "var(--glass-filter)",
        }}>
          <Check size={16} color={C.blue} />
          <span style={{ color: C.text, fontSize: 13, fontWeight: 700 }}>{seleccionados.length} material{seleccionados.length === 1 ? "" : "es"}</span>
          <span style={{ color: obrasPedido.length ? C.dim : C.red, fontSize: 11.5, fontWeight: 650 }}>
            {obrasPedido.length
              ? `para ${obrasPedido.map((obra) => obra.codigo).join(", ")}`
              : "falta marcar las obras"}
          </span>
          <button type="button" onClick={() => setSelectorObrasAvisoAbierto(true)} style={{ border: "none", background: "transparent", color: C.blue, cursor: "pointer", fontFamily: C.sans, fontSize: 11.5, fontWeight: 700, padding: 0 }}>
            {obrasPedido.length ? "Cambiar obras" : "Elegir obras"}
          </button>
          <button type="button" onClick={() => setElegidos(new Set())} style={{ ...control, padding: "6px 10px", fontSize: 12, color: C.dim }}>Limpiar</button>
          <div style={{ marginLeft: "auto", display: "flex", gap: 8, flexWrap: "wrap" }}>
            <button type="button" onClick={copiar} style={{ ...control, display: "inline-flex", alignItems: "center", gap: 6, fontWeight: 700 }}><Copy size={14} /> Copiar</button>
            <button
              type="button"
              onClick={() => avisarPanol("compras")}
              disabled={comprasBusy}
              title={obrasPedido.length ? `Un pedido por obra: ${obrasPedido.map((obra) => obra.codigo).join(", ")}` : "Primero marcá para qué obras es el pedido"}
              style={{ border: "none", background: C.blue, color: "#fff", borderRadius: 9, padding: "8px 14px", cursor: "pointer", fontFamily: C.sans, fontSize: 12.5, fontWeight: 700, display: "inline-flex", alignItems: "center", gap: 7 }}
            >
              <ShoppingCart size={14} /> Pedir a compras
            </button>
            {!soloPedirACompras ? (
              <button
                type="button"
                onClick={() => avisarPanol("panol")}
                title={obrasAvisoSeleccionadas.length ? "El material ya fue comprado: preparar aviso de recepción en pañol" : "Primero elegí una o varias obras para el aviso"}
                style={{ border: `1px solid ${C.greenB}`, background: "var(--green-soft)", color: C.green, borderRadius: 9, padding: "8px 14px", cursor: "pointer", fontFamily: C.sans, fontSize: 12.5, fontWeight: 700, display: "inline-flex", alignItems: "center", gap: 7 }}
              >
                <Send size={14} /> Avisar a pañol
              </button>
            ) : null}
          </div>
        </MotionDiv>
      ) : null}
      </AnimatePresence>

      {avisoPreparacion ? (
        <div
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setAvisoPreparacion(null);
          }}
          style={{
            position: "fixed",
            inset: 0,
            zIndex: 1200,
            display: "grid",
            placeItems: "center",
            padding: 16,
            background: "rgba(3, 7, 18, .62)",
            backdropFilter: "blur(7px)",
            WebkitBackdropFilter: "blur(7px)",
          }}
        >
          <section role="dialog" aria-modal="true" aria-labelledby="preparar-aviso-title" style={{ ...panel, width: "min(620px, 100%)", maxHeight: "calc(100vh - 32px)", overflowY: "auto", padding: isMobile ? 16 : 20, boxShadow: "0 26px 70px rgba(0,0,0,.34)", display: "grid", gap: 16 }}>
            <header style={{ display: "flex", alignItems: "flex-start", gap: 12 }}>
              <span style={{ width: 38, height: 38, borderRadius: 11, display: "grid", placeItems: "center", flexShrink: 0, color: C.green, border: `1px solid ${C.greenB}`, background: "var(--green-soft)" }}>
                <Send size={18} />
              </span>
              <div style={{ minWidth: 0, flex: 1 }}>
                <h3 id="preparar-aviso-title" style={{ margin: 0, color: C.text, fontSize: 17, fontWeight: 750 }}>{avisoPreparacion.destino === "compras" ? "Pedir a compras" : "Preparar aviso a pañol"}</h3>
                <p style={{ margin: "4px 0 0", color: C.dim, fontSize: 12, fontWeight: 600, lineHeight: 1.45 }}>
                  {avisoPreparacion.destino === "compras"
                    ? "Revisá las cantidades y el título. Se crea un pedido por obra, con lo seleccionado."
                    : "Revisá cómo se identifica. En el paso siguiente elegís la sede y confirmás los renglones."}
                </p>
              </div>
              <button type="button" onClick={() => setAvisoPreparacion(null)} aria-label="Cerrar" style={{ border: `1px solid ${C.border}`, background: "var(--panel-2)", color: C.dim, borderRadius: 9, width: 32, height: 32, display: "grid", placeItems: "center", cursor: "pointer" }}>
                <X size={15} />
              </button>
            </header>

            <div style={{ display: "flex", alignItems: "center", gap: 7, flexWrap: "wrap", padding: 10, border: `1px solid ${C.border}`, borderRadius: 10, background: "var(--panel-2)" }}>
              {avisoPreparacion.obras.map((obra) => {
                const renglones = avisoPreparacion.items.filter((item) => item.obra_id === obra.id).length;
                return (
                  <span key={obra.id} style={{ display: "inline-flex", alignItems: "center", gap: 6, border: `1px solid ${C.greenB}`, background: "var(--green-soft)", color: C.green, borderRadius: 999, padding: "5px 9px", fontSize: 11.5, fontWeight: 700 }}>
                    {obra.codigo} <small style={{ color: C.dim, fontSize: 10, fontWeight: 650 }}>{renglones} ítem{renglones === 1 ? "" : "s"}</small>
                  </span>
                );
              })}
              <span style={{ marginLeft: "auto", color: C.text, fontFamily: C.mono, fontSize: 11.5, fontWeight: 700 }}>{avisoPreparacion.items.length} renglones</span>
            </div>

            {(avisoPreparacion.yaAvisados || avisoPreparacion.cubiertos) ? (
              <div style={{ border: `1px solid ${C.cyanB}`, background: C.cyanL, color: C.cyan, borderRadius: 9, padding: "8px 10px", fontSize: 11.5, fontWeight: 650, lineHeight: 1.45 }}>
                {avisoPreparacion.yaAvisados ? `${avisoPreparacion.yaAvisados} ${avisoPreparacion.yaAvisados === 1 ? "asignación ya tenía" : "asignaciones ya tenían"} ${avisoPreparacion.destino === "compras" ? "un pedido o aviso abierto" : "un aviso abierto"}. ` : ""}
                {avisoPreparacion.cubiertos ? `${avisoPreparacion.cubiertos} se ${avisoPreparacion.cubiertos === 1 ? "cubre" : "cubren"} con stock libre.` : ""}
                {(avisoPreparacion.yaAvisados || avisoPreparacion.cubiertos) ? ` No se duplicarán en este ${avisoPreparacion.destino === "compras" ? "pedido" : "aviso"}.` : ""}
              </div>
            ) : null}

            <section style={{ display: "grid", gap: 8 }}>
              <div>
                <div style={{ color: C.text, fontSize: 12.5, fontWeight: 750 }}>{avisoPreparacion.destino === "compras" ? "Cantidad a pedir" : "Cantidad que va a ingresar"}</div>
                <div style={{ marginTop: 2, color: C.dim, fontSize: 10.5, fontWeight: 600, lineHeight: 1.4 }}>
                  {avisoPreparacion.destino === "compras"
                    ? "Va lo que falta en cada obra; podés pedir más. En 0 no se pide."
                    : "Ajustala por producto y por obra. En 0 no se incluye en el aviso."}
                </div>
              </div>
              <div style={{ display: "grid", gap: 7, maxHeight: 280, overflowY: "auto", paddingRight: 3 }}>
                {avisoPreparacion.items.map((item, indice) => (
                  <div key={`${item.obra_id}-${item.material_id}-${indice}`} style={{ display: "grid", gridTemplateColumns: isMobile ? "minmax(0,1fr) 88px" : "minmax(0,1fr) 118px", gap: 10, alignItems: "center", border: `1px solid ${C.border}`, background: "var(--panel-2)", borderRadius: 10, padding: "9px 10px" }}>
                    <div style={{ minWidth: 0 }}>
                      <div style={{ color: C.text, fontSize: 12, fontWeight: 700, overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" }}>{item.descripcion}</div>
                      <div style={{ display: "flex", gap: 6, alignItems: "center", flexWrap: "wrap", marginTop: 4, color: C.dim, fontSize: 10.5, fontWeight: 650 }}>
                        <span style={{ color: C.green }}>{item.obra_codigo}</span>
                        {item.codigo ? <span style={{ fontFamily: C.mono }}>{item.codigo}</span> : null}
                        <span>{avisoPreparacion.destino === "compras" ? "falta" : "máx."} {mostrarNumero(item.cantidadMaxima)} {item.unidad}</span>
                      </div>
                    </div>
                    <label style={{ display: "grid", gap: 3 }}>
                      <span style={{ color: C.dim, fontSize: 9, fontWeight: 750, textTransform: "uppercase", letterSpacing: .55 }}>{avisoPreparacion.destino === "compras" ? "Pedir" : "Ingresa"}</span>
                      <div style={{ display: "flex", alignItems: "center", gap: 5, border: `1px solid ${C.greenB}`, background: "var(--panel-solid)", borderRadius: 8, padding: "0 7px" }}>
                        <input
                          type="number"
                          min="0"
                          max={avisoPreparacion.destino === "compras" ? undefined : item.cantidadMaxima}
                          step="any"
                          value={item.cantidad}
                          onChange={(event) => cambiarCantidadAviso(indice, event.target.value)}
                          onBlur={(event) => {
                            const valor = Number(event.target.value);
                            const maximo = Number(item.cantidadMaxima || 0);
                            let ajustado = Number.isFinite(valor) ? Math.max(0, valor) : 0;
                            if (avisoPreparacion.destino === "compras") {
                              if (ajustado > 0 && ajustado < maximo) ajustado = maximo;
                            } else {
                              ajustado = Math.min(maximo, ajustado);
                            }
                            cambiarCantidadAviso(indice, redondear(ajustado));
                          }}
                          aria-label={`Cantidad de ${item.descripcion} para ${item.obra_codigo}`}
                          style={{ width: "100%", minWidth: 0, border: "none", outline: "none", background: "transparent", color: C.green, padding: "8px 0", fontFamily: C.mono, fontSize: 12.5, fontWeight: 750 }}
                        />
                        <span style={{ color: C.dim, fontSize: 9.5, fontWeight: 700, whiteSpace: "nowrap" }}>{item.unidad}</span>
                      </div>
                    </label>
                  </div>
                ))}
              </div>
            </section>

            <div style={{ display: "grid", gap: 6 }}>
              <span style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 10, color: C.dim, fontSize: 10.5, fontWeight: 700, letterSpacing: .65, textTransform: "uppercase" }}>
                <span>Título del {avisoPreparacion.destino === "compras" ? "pedido" : "aviso"} *</span>
                <button
                  type="button"
                  onClick={() => setAvisoPreparacion((current) => current ? ({
                    ...current,
                    titulo: tituloAvisoSugerido(current.items, current.obras, current.destino),
                    tituloManual: false,
                  }) : current)}
                  title="Volver a generar el título según los productos y cantidades"
                  style={{ border: "none", background: "transparent", color: C.violet, padding: 0, cursor: "pointer", display: "inline-flex", alignItems: "center", gap: 4, fontFamily: C.sans, fontSize: 10.5, fontWeight: 750, letterSpacing: 0, textTransform: "none" }}
                >
                  <Sparkles size={12} /> Sugerir título
                </button>
              </span>
              <input
                autoFocus
                value={avisoPreparacion.titulo}
                onChange={(event) => setAvisoPreparacion((current) => ({ ...current, titulo: event.target.value, tituloManual: true }))}
                placeholder="Ej: Griferías para 37-34 y 37-44"
                style={{ ...control, cursor: "text", width: "100%", boxSizing: "border-box", padding: "10px 11px", fontSize: 13 }}
              />
            </div>

            <label style={{ display: "grid", gap: 6 }}>
              <span style={{ color: C.dim, fontSize: 10.5, fontWeight: 700, letterSpacing: .65, textTransform: "uppercase" }}>Observaciones</span>
              <textarea
                value={avisoPreparacion.observaciones}
                onChange={(event) => setAvisoPreparacion((current) => ({ ...current, observaciones: event.target.value }))}
                placeholder={avisoPreparacion.destino === "compras"
                  ? "Para cuándo se necesita, proveedor preferido o cualquier indicación para Compras…"
                  : "Qué llega, cómo viene embalado, remito, contacto o cualquier indicación para pañol…"}
                rows={4}
                style={{ ...control, cursor: "text", width: "100%", boxSizing: "border-box", resize: "vertical", minHeight: 88, padding: "10px 11px", fontSize: 13, lineHeight: 1.45 }}
              />
            </label>

            <footer style={{ display: "flex", justifyContent: "flex-end", gap: 9, flexWrap: "wrap" }}>
              <button type="button" onClick={() => setAvisoPreparacion(null)} style={{ ...control, padding: "9px 13px" }}>Cancelar</button>
              <button type="button" onClick={continuarAvisoPanol} disabled={!avisoPreparacion.titulo.trim() || comprasBusy} style={{ border: "none", background: avisoPreparacion.titulo.trim() ? (avisoPreparacion.destino === "compras" ? C.blue : C.green) : C.border2, color: "#fff", borderRadius: 9, padding: "9px 15px", cursor: avisoPreparacion.titulo.trim() && !comprasBusy ? "pointer" : "not-allowed", fontFamily: C.sans, fontSize: 12.5, fontWeight: 700, display: "inline-flex", alignItems: "center", gap: 7 }}>
                {avisoPreparacion.destino === "compras"
                  ? <>{comprasBusy ? "Creando…" : "Crear pedido"} <ShoppingCart size={14} /></>
                  : <>Revisar aviso <Send size={14} /></>}
              </button>
            </footer>
          </section>
        </div>
      ) : null}

      <EnviarAPanolModal
        open={!!panolPrefill}
        profile={profile}
        prefill={panolPrefill}
        showPrices={false}
        requireCatalogLinks
        onSaved={async (envioId) => {
          await marcarAvisoPlanillaComoComprado(envioId);
        }}
        onClose={(saved) => {
          setPanolPrefill(null);
          if (saved) {
            setElegidos(new Set());
            cargar(linea);
          }
        }}
      />
    </div>
  );
}
