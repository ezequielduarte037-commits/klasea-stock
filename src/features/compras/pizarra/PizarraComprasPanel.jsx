import { useCallback, useEffect, useId, useLayoutEffect, useMemo, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { useNavigate } from "react-router-dom";
import {
  ArrowDown, ArrowUp, Check, CheckCheck, Copy, ListChecks, LoaderCircle, Plus, Printer, RotateCcw, Settings2, Tag as TagIcon, Trash2, Truck, X,
} from "lucide-react";
import { supabase } from "@/supabaseClient";
import { useToast } from "@/components/ui/Toast";
import { useConfirm } from "@/components/ui/ConfirmDialog";
import Cargando from "@/components/ui/Cargando";
import { textoPedido } from "../calendario/calendario";
import { cargarDatosCalendario } from "../calendario/calendarioApi";
import { Aviso, Buscar, Cabecera, Modal } from "../ui";
import {
  ESTADOS, ORDEN_ESTADOS, PENDIENTES, armarAgenda, celda, compararLineas, diasTexto, dm, etiquetaLinea,
  isoFecha, repartirItems, semanaDe, semanaEnPalabras,
} from "./pizarra";
import {
  actualizarColumna, cargarPizarra, crearColumna, guardarEstado, guardarEstados, guardarOrden, guardarSemana,
  cargarProveedoresProductos,
} from "./pizarraApi";
import { imprimirPizarra } from "./pizarraImpresion";
import { CSS_PIZARRA } from "./estilosPizarra";

/**
 * Pizarra de Compras (03/12/2026): como Fechas de Obras, pero con proveedores
 * y rubros. Barcos en filas, proveedores y rubros en columnas; cada casillero
 * es cuándo hay que pedir (desmolde + semanas de la columna) y en qué está.
 * Se arma a medida desde «Columnas» y se imprime para el corcho.
 */

const TIPOS = [["todas", "Todo"], ["proveedor", "Proveedores"], ["rubro", "Rubros"]];
const ITEMS_EN_DETALLE = 10;

function fmtCant(n) {
  const v = Math.round(Number(n) * 100) / 100;
  return Number.isInteger(v) ? String(v) : String(v).replace(".", ",");
}

function hoyIso() {
  return isoFecha(new Date());
}

export default function PizarraComprasPanel({ profile }) {
  const toast = useToast();
  const confirm = useConfirm();
  const canalId = useId();
  const navigate = useNavigate();
  const puedeEditar = !!profile?.is_admin || ["admin", "compras", "oficina"].includes(profile?.role);

  const [datos, setDatos] = useState(null);
  const [error, setError] = useState("");
  const [cargando, setCargando] = useState(true);
  const [items, setItems] = useState(null); // Map col|obra → ítems, o null mientras cuenta
  const [provProductos, setProvProductos] = useState(null); // material_id → { principal, alternativos }
  const [errorItems, setErrorItems] = useState(false);
  const [linea, setLinea] = useState("todas");
  const [tipo, setTipo] = useState("todas");
  const [busqueda, setBusqueda] = useState("");
  const [verSinDesmolde, setVerSinDesmolde] = useState(false);
  const [detalle, setDetalle] = useState(null); // { obraId, columnaId, rect }
  const [fila, setFila] = useState(null); // { obraId, rect }
  const [config, setConfig] = useState(false);
  const guardando = useRef(0);

  const cargar = useCallback(async ({ silencioso = false } = {}) => {
    if (!silencioso) setCargando(true);
    try {
      const d = await cargarPizarra();
      setDatos(d);
      setError("");
    } catch (e) {
      setError(e?.message || "No se pudo cargar la pizarra.");
    } finally {
      setCargando(false);
    }
  }, []);

  // Lo que falta en la lista de cada barco: tarda (calcula la planilla de cada
  // línea), así que se trae aparte y la pizarra se ve antes.
  const contarItems = useCallback(async () => {
    setItems(null);
    setErrorItems(false);
    try {
      const [cal, provs] = await Promise.all([
        cargarDatosCalendario(),
        // Si falla, la pizarra cuenta igual con el proveedor de la ficha.
        cargarProveedoresProductos().catch(() => null),
      ]);
      setProvProductos(provs);
      setItems(cal.necesidades);
    } catch {
      setErrorItems(true);
      setItems([]);
    }
  }, []);

  useEffect(() => { cargar(); contarItems(); }, [cargar, contarItems]);

  useEffect(() => {
    let espera = null;
    const refrescar = () => {
      if (guardando.current > 0) return;
      clearTimeout(espera);
      espera = setTimeout(() => cargar({ silencioso: true }), 500);
    };
    const ch = supabase.channel(`pizarra-compras-${canalId}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "compras_pizarra_estados" }, refrescar)
      .on("postgres_changes", { event: "*", schema: "public", table: "compras_pizarra_columnas" }, refrescar)
      .on("postgres_changes", { event: "*", schema: "public", table: "compras_pizarra_semanas" }, refrescar)
      .subscribe();
    return () => { clearTimeout(espera); supabase.removeChannel(ch); };
  }, [canalId, cargar]);

  const hoy = useMemo(() => new Date(new Date().setHours(0, 0, 0, 0)), []);
  const columnas = useMemo(() => datos?.columnas ?? [], [datos]);
  const columnasVisibles = useMemo(
    () => columnas.filter((c) => tipo === "todas" || c.tipo === tipo),
    [columnas, tipo],
  );
  const itemsPorCelda = useMemo(
    () => (Array.isArray(items) ? repartirItems(items, columnas, provProductos) : null),
    [items, columnas, provProductos],
  );

  const celdaDe = useCallback((obra, columna) => celda({
    obra,
    columna,
    estado: datos?.estados.get(`${obra.id}|${columna.id}`) || null,
    semanas: datos?.semanas ?? new Map(),
    hoy,
  }), [datos, hoy]);

  const lineas = useMemo(() => {
    const set = new Set((datos?.obras ?? []).filter((o) => o.desmolde).map((o) => o.linea));
    return [...set].sort(compararLineas);
  }, [datos]);

  const sinDesmolde = useMemo(() => (datos?.obras ?? []).filter((o) => !o.desmolde), [datos]);

  const grupos = useMemo(() => {
    const q = busqueda.trim().toLowerCase();
    const map = new Map();
    for (const o of datos?.obras ?? []) {
      if (!o.desmolde && !verSinDesmolde) continue;
      if (linea !== "todas" && o.linea !== linea) continue;
      if (q && !o.codigo.toLowerCase().includes(q)) continue;
      if (!map.has(o.linea)) map.set(o.linea, []);
      map.get(o.linea).push(o);
    }
    for (const lista of map.values()) {
      lista.sort((a, b) => (a.desmolde || "9999").localeCompare(b.desmolde || "9999") || a.codigo.localeCompare(b.codigo, "es", { numeric: true }));
    }
    return [...map.entries()].sort((a, b) => compararLineas(a[0], b[0])).map(([l, obras]) => ({ linea: l, obras }));
  }, [datos, linea, busqueda, verSinDesmolde]);

  const agenda = useMemo(() => {
    const casilleros = [];
    for (const g of grupos) {
      for (const obra of g.obras) {
        for (const columna of columnasVisibles) casilleros.push({ obra, columna, c: celdaDe(obra, columna) });
      }
    }
    return armarAgenda(casilleros, hoy);
  }, [grupos, columnasVisibles, celdaDe, hoy]);

  const obraPorId = useMemo(() => new Map((datos?.obras ?? []).map((o) => [o.id, o])), [datos]);
  const columnaPorId = useMemo(() => new Map(columnas.map((c) => [c.id, c])), [columnas]);

  /* ── Guardar ── */

  function ponerEstadoLocal(obraId, columnaId, fila) {
    setDatos((prev) => {
      if (!prev) return prev;
      const estados = new Map(prev.estados);
      const k = `${obraId}|${columnaId}`;
      if (fila) estados.set(k, fila); else estados.delete(k);
      return { ...prev, estados };
    });
  }

  async function conGuardado(fn) {
    guardando.current += 1;
    try { return await fn(); } finally { setTimeout(() => { guardando.current -= 1; }, 600); }
  }

  async function cambiarEstado(obraId, columnaId, cambios) {
    const k = `${obraId}|${columnaId}`;
    const antes = datos?.estados.get(k) || null;
    let nueva = null;
    if (cambios) {
      nueva = { ...(antes || {}), obra_id: obraId, columna_id: columnaId, ...cambios };
      if (nueva.estado === "pedido" && !nueva.fecha_pedido) nueva.fecha_pedido = hoyIso();
      if (nueva.estado === "recibido" && !nueva.fecha_llegada) nueva.fecha_llegada = hoyIso();
    }
    ponerEstadoLocal(obraId, columnaId, nueva);
    try {
      await conGuardado(async () => {
        const guardada = await guardarEstado(obraId, columnaId, nueva && {
          estado: nueva.estado,
          fecha_pedido: nueva.fecha_pedido || null,
          fecha_llegada: nueva.fecha_llegada || null,
          nota: nueva.nota?.trim() || null,
        });
        if (guardada) ponerEstadoLocal(obraId, columnaId, guardada);
      });
    } catch (e) {
      ponerEstadoLocal(obraId, columnaId, antes);
      toast.error(e?.message || "No se pudo guardar.");
    }
  }

  async function marcarFilaRecibida(obra, claves) {
    const cols = columnas.filter((c) => claves.includes(celdaDe(obra, c).clave));
    if (!cols.length) return;
    const ok = await confirm({
      title: `Marcar recibido en la ${obra.codigo}`,
      message: `${cols.map((c) => c.nombre).join(", ")}. Queda con la fecha de hoy.`,
      confirmLabel: "Marcar recibido",
    });
    if (!ok) return;
    const filas = cols.map((c) => ({ obra_id: obra.id, columna_id: c.id, estado: "recibido", fecha_llegada: hoyIso() }));
    filas.forEach((f) => ponerEstadoLocal(f.obra_id, f.columna_id, f));
    setFila(null);
    try {
      await conGuardado(async () => {
        const guardadas = await guardarEstados(filas);
        guardadas.forEach((g) => ponerEstadoLocal(g.obra_id, g.columna_id, g));
      });
      toast.success(`${filas.length} ${filas.length === 1 ? "casillero" : "casilleros"} en recibido.`);
    } catch (e) {
      toast.error(e?.message || "No se pudo guardar.");
      cargar({ silencioso: true });
    }
  }

  function imprimir() {
    const filtro = [linea !== "todas" ? etiquetaLinea(linea) : "", tipo !== "todas" ? TIPOS.find((t) => t[0] === tipo)[1] : "", busqueda.trim()].filter(Boolean).join(" · ");
    const ok = imprimirPizarra({ grupos, columnas: columnasVisibles, celdaDe, agenda, filtro });
    if (!ok) toast.error("El navegador bloqueó la ventana para imprimir.");
  }

  function copiar(texto, mensaje) {
    navigator.clipboard?.writeText(texto)
      .then(() => toast.success(mensaje))
      .catch(() => toast.error("No se pudo copiar."));
  }

  // La lista del barco (Materiales) filtrada por el proveedor o rubro y con lo
  // pendiente ya tildado, lista para pedir a Compras o cambiar de estado.
  function abrirLista(obra, columna, lista) {
    const linea = lista[0]?.linea || obra.linea;
    const ids = [...new Set(lista.flatMap((x) => [x.filaId, x.material_id]).filter(Boolean))];
    navigate(`/materiales?linea=${encodeURIComponent(linea)}&obra=${encodeURIComponent(obra.id)}`, {
      state: { focoPizarra: { obraId: obra.id, tipo: columna.tipo, nombre: columna.nombre, ids } },
    });
  }

  function abrirDetalle(e, obra, columna) {
    setFila(null);
    setDetalle({ obraId: obra.id, columnaId: columna.id, rect: e.currentTarget.getBoundingClientRect() });
  }

  function abrirAgenda(e, x) {
    setFila(null);
    setDetalle({ obraId: x.obra.id, columnaId: x.columna.id, rect: e.currentTarget.getBoundingClientRect() });
  }

  if (cargando && !datos) return <div className="pz"><style href="klasea-pizarra" precedence="default">{CSS_PIZARRA}</style><Cargando llenar texto="Armando la pizarra" /></div>;

  const nAtrasado = agenda.find((c) => c.clave === "atrasado")?.total || 0;
  const nSemana = agenda.find((c) => c.clave === "semana")?.total || 0;

  const det = detalle && obraPorId.get(detalle.obraId) && columnaPorId.get(detalle.columnaId)
    ? { ...detalle, obra: obraPorId.get(detalle.obraId), columna: columnaPorId.get(detalle.columnaId) }
    : null;
  const filaObra = fila && obraPorId.get(fila.obraId);

  return (
    <div className="pz">
      <style href="klasea-pizarra" precedence="default">{CSS_PIZARRA}</style>
      <Cabecera
        eyebrow="Compras · Planificar"
        titulo="Pizarra de"
        acento="compras"
        sub={(
          <>
            Cada casillero es cuándo pedirle a ese proveedor o rubro para ese barco: desmolde + semanas.
            {nAtrasado > 0 && <> · <b className="mono pz-t" data-tono="rojo">{nAtrasado}</b> atrasados</>}
            {nSemana > 0 && <> · <b className="mono pz-t" data-tono="violeta">{nSemana}</b> para pedir esta semana</>}
          </>
        )}
        acciones={(
          <>
            <button type="button" className="ui-btn ui-btn-suave" onClick={imprimir}><Printer size={15} /> Imprimir</button>
            {puedeEditar && <button type="button" className="ui-btn ui-btn-suave" onClick={() => setConfig(true)}><Settings2 size={15} /> Columnas</button>}
            <button type="button" className="cmp-btn-ic" onClick={() => { cargar(); contarItems(); }} title="Actualizar" aria-label="Actualizar">
              {cargando ? <LoaderCircle size={15} className="spin" /> : <RotateCcw size={15} />}
            </button>
          </>
        )}
      />

      {error && <Aviso tono="rojo" onCerrar={() => setError("")}>{error}</Aviso>}

      <Agenda agenda={agenda} onAbrir={abrirAgenda} />

      <div className="cmp-filtros pz-filtros">
        <div className="cmp-seg" role="radiogroup" aria-label="Línea">
          {["todas", ...lineas].map((l) => (
            <button key={l} type="button" role="radio" aria-checked={linea === l} className={linea === l ? "on" : ""} onClick={() => setLinea(l)}>
              {l === "todas" ? "Todas" : etiquetaLinea(l)}
            </button>
          ))}
        </div>
        <div className="cmp-seg" role="radiogroup" aria-label="Columnas">
          {TIPOS.map(([k, l]) => (
            <button key={k} type="button" role="radio" aria-checked={tipo === k} className={tipo === k ? "on" : ""} onClick={() => setTipo(k)}>{l}</button>
          ))}
        </div>
        <Buscar value={busqueda} onChange={setBusqueda} placeholder="Barco" />
        {sinDesmolde.length > 0 && (
          <label className="pz-check">
            <input type="checkbox" checked={verSinDesmolde} onChange={(e) => setVerSinDesmolde(e.target.checked)} />
            Sin desmolde <span className="mono">{sinDesmolde.length}</span>
          </label>
        )}
        <span className="pz-items-estado">
          {items == null ? <><LoaderCircle size={12} className="spin" /> Contando lo que falta en cada barco</> : errorItems ? "No se pudo contar lo de las listas" : null}
        </span>
      </div>

      <Leyenda />

      {columnasVisibles.length === 0 ? (
        <div className="pz-vacio">
          No hay columnas. {puedeEditar && <button type="button" className="cmp-link" onClick={() => setConfig(true)}>Agregar proveedores o rubros</button>}
        </div>
      ) : grupos.length === 0 ? (
        <div className="pz-vacio">Ningún barco con estos filtros.</div>
      ) : grupos.map((g, gi) => (
        <TablaLinea
          key={g.linea}
          i={gi}
          linea={g.linea}
          obras={g.obras}
          columnas={columnasVisibles}
          semanas={datos.semanas}
          celdaDe={celdaDe}
          itemsPorCelda={itemsPorCelda}
          hoy={hoy}
          activa={det ? `${det.obra.id}|${det.columna.id}` : null}
          onCelda={abrirDetalle}
          onFila={(e, obra) => { setDetalle(null); setFila({ obraId: obra.id, rect: e.currentTarget.getBoundingClientRect() }); }}
        />
      ))}

      {det && (
        <Detalle
          key={`${det.obra.id}|${det.columna.id}`}
          obra={det.obra}
          columna={det.columna}
          c={celdaDe(det.obra, det.columna)}
          items={itemsPorCelda ? (itemsPorCelda.get(`${det.columna.id}|${det.obra.id}`) || []) : null}
          tambien={itemsPorCelda?.tambien?.get(`${det.columna.id}|${det.obra.id}`) || []}
          rect={det.rect}
          editable={puedeEditar}
          onEstado={(cambios) => cambiarEstado(det.obra.id, det.columna.id, cambios)}
          onAbrirLista={(lista) => abrirLista(det.obra, det.columna, lista)}
          onCopiar={(lista) => copiar(textoPedido(det.columna.nombre, det.obra.codigo, lista), `Pedido de la ${det.obra.codigo} copiado (${lista.length} renglones).`)}
          onCerrar={() => setDetalle(null)}
        />
      )}

      {filaObra && (
        <MenuFila
          obra={filaObra}
          columnas={columnas}
          celdaDe={celdaDe}
          rect={fila.rect}
          editable={puedeEditar}
          onMarcar={(claves) => marcarFilaRecibida(filaObra, claves)}
          onCerrar={() => setFila(null)}
        />
      )}

      {config && datos && (
        <ConfigColumnas
          columnas={columnas}
          semanas={datos.semanas}
          lineas={lineas}
          sugerencias={datos.sugerencias}
          onCerrar={() => setConfig(false)}
          onCambio={() => cargar({ silencioso: true })}
          conGuardado={conGuardado}
          setDatos={setDatos}
        />
      )}
    </div>
  );
}

/* ── Agenda: qué pedir y a quién, por cuándo ── */

function Agenda({ agenda, onAbrir }) {
  return (
    <section className="pz-agenda" aria-label="Agenda de pedidos">
      {agenda.map((carril) => (
        <div key={carril.clave} className="pz-carril" data-tono={carril.tono}>
          <header className="pz-carril-cab">
            <span>{carril.label}</span>
            <b className="mono">{carril.total}</b>
          </header>
          <div className="pz-carril-cuerpo">
            {carril.grupos.length === 0 ? <div className="pz-carril-nada">Nada</div> : carril.grupos.map((g) => (
              <div key={g.columna.id} className="pz-ag-grupo">
                <div className="pz-ag-nom">
                  {g.columna.tipo === "proveedor" ? <Truck size={12} /> : <TagIcon size={12} />}
                  <span>{g.columna.nombre}</span>
                </div>
                <div className="pz-ag-barcos">
                  {g.barcos.map((x) => (
                    <button key={x.obra.id} type="button" className="pz-ag-barco" data-tono={x.c.tono} onClick={(e) => onAbrir(e, x)} title={`${g.columna.nombre} · ${x.obra.codigo}`}>
                      <b className="mono">{x.obra.codigo}</b>
                      <span className="mono">{carril.clave === "recibir" ? (x.c.llegada ? `llega ${dm(x.c.llegada)}` : ESTADOS[x.c.clave].label) : dm(x.c.fecha)}</span>
                    </button>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </div>
      ))}
    </section>
  );
}

function Leyenda() {
  const pend = [["vencido", "Vencido"], ["ya", "Pedir en 2 semanas"], ["proximo", "Próximo (6 semanas)"], ["tiempo", "Con tiempo"]];
  return (
    <div className="pz-leyenda">
      {pend.map(([k, l]) => <span key={k}><i className="pz-ley" data-clave={k} data-tono={PENDIENTES[k].tono} />{l}</span>)}
      <span className="pz-ley-sep" />
      {ORDEN_ESTADOS.map((k) => <span key={k}><i className="pz-ley lleno" data-tono={ESTADOS[k].tono} />{ESTADOS[k].label}</span>)}
      <span><i className="pz-ley" data-clave="confirmar" />Viejo: confirmar si ya está</span>
    </div>
  );
}

/* ── Una tabla por línea ── */

function TablaLinea({ i, linea, obras, columnas, semanas, celdaDe, itemsPorCelda, hoy, activa, onCelda, onFila }) {
  const cols = columnas.filter((col) => obras.some((o) => celdaDe(o, col).aplica));
  return (
    <section className="pz-linea" style={{ animationDelay: `${Math.min(i, 6) * 40}ms` }}>
      <header className="pz-banda">
        <span className="pz-banda-nom">{etiquetaLinea(linea)}</span>
        <span className="pz-banda-dato">{obras.length} {obras.length === 1 ? "barco" : "barcos"}</span>
        <span className="pz-banda-dato">{cols.length} columnas</span>
      </header>
      <div className="pz-scroll">
        <table className="pz-tabla">
          <thead>
            <tr>
              <th className="pz-th-barco">Barco</th>
              {cols.map((col) => {
                const s = semanaDe(semanas, col.id, linea);
                return (
                  <th key={col.id} title={`${col.nombre}${s ? ` · ${semanaEnPalabras(s.semana)}` : " · sin semana cargada"}`}>
                    <div className="pz-th">
                      <span className="pz-th-nom">
                        {col.tipo === "proveedor" ? <Truck size={11} /> : <TagIcon size={11} />}
                        {col.corto || col.nombre}
                      </span>
                      <span className="pz-th-sem mono">{s ? `${s.semana > 0 ? "+" : ""}${String(s.semana).replace(".", ",")} sem` : "—"}</span>
                    </div>
                  </th>
                );
              })}
            </tr>
          </thead>
          <tbody>
            {obras.map((o) => {
              const dDesm = o.desmolde ? Math.round((new Date(`${o.desmolde}T00:00:00`) - hoy) / 86400000) : null;
              return (
                <tr key={o.id}>
                  <th scope="row" className="pz-barco">
                    <button type="button" onClick={(e) => onFila(e, o)} title="Acciones del barco">
                      <b className="mono">{o.codigo}</b>
                      <small>
                        {o.desmolde ? <>desm. <span className="mono">{dm(o.desmolde)}</span>{!o.desmoldeReal && " est."}</> : "sin desmolde"}
                        {dDesm != null && dDesm > 0 && <> · en {diasTexto(dDesm).replace("en ", "")}</>}
                      </small>
                    </button>
                  </th>
                  {cols.map((col) => {
                    const c = celdaDe(o, col);
                    const k = `${col.id}|${o.id}`;
                    const n = itemsPorCelda?.get(k)?.length || 0;
                    return (
                      <td key={col.id} className="pz-td">
                        {c.aplica ? (
                          <Casillero c={c} n={n} activo={activa === `${o.id}|${col.id}`} onClick={(e) => onCelda(e, o, col)} titulo={`${col.nombre} · ${o.codigo}`} />
                        ) : <span className="pz-na" title="No corresponde a esta línea" />}
                      </td>
                    );
                  })}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </section>
  );
}

function Casillero({ c, n, activo, onClick, titulo }) {
  const esEstado = Boolean(ESTADOS[c.clave]);
  let arriba = c.fecha ? dm(c.fecha) : "—";
  let abajo = "";
  if (esEstado) {
    abajo = ESTADOS[c.clave].label;
    if (c.clave === "pedido" || c.clave === "cotizando") {
      if (c.llegada) { arriba = dm(c.llegada); abajo = c.llegadaVencida ? "no llegó" : "llega"; }
      else if (c.estado?.fecha_pedido) arriba = dm(c.estado.fecha_pedido);
    }
    if (c.clave === "recibido" && c.estado?.fecha_llegada) arriba = dm(c.estado.fecha_llegada);
  } else if (c.clave === "sin_regla") { arriba = "—"; abajo = "sin semana"; }
  else if (c.clave === "sin_desmolde") { arriba = "—"; abajo = "sin desmolde"; }
  else if (c.clave === "confirmar") abajo = "¿ya está?";
  else abajo = diasTexto(c.dias);

  return (
    <button
      type="button"
      className={`pz-cas${esEstado ? " lleno" : ""}${activo ? " activo" : ""}${c.llegadaVencida ? " tarde" : ""}`}
      data-clave={c.clave}
      data-tono={c.tono}
      onClick={onClick}
      title={titulo}
    >
      <span className="pz-cas-f mono">{arriba}</span>
      <span className="pz-cas-t">
        {esEstado && c.clave === "recibido" && <Check size={11} strokeWidth={2.6} />}
        {abajo}
      </span>
      {n > 0 && !["recibido", "no_va"].includes(c.clave) && <span className="pz-cas-n mono" title={`${n} renglones pendientes en la lista del barco`}>{n}</span>}
    </button>
  );
}

/* ── Globo sobre el casillero (hoja de abajo en el celular) ── */

function useUbicar(rect, ancho, onCerrar) {
  const ref = useRef(null);
  const [pos, setPos] = useState(null);
  // Se vuelve a ubicar cada vez que el globo cambia de alto (cuando llegan los
  // ítems de la lista crece): abajo del casillero si entra, si no arriba, y si
  // tampoco, pegado al borde de la pantalla. Nunca se sale por arriba.
  useLayoutEffect(() => {
    const el = ref.current;
    if (!el || !rect) return undefined;
    const ubicar = () => {
      const alto = el.offsetHeight;
      const vw = window.innerWidth;
      const vh = window.innerHeight;
      let left = Math.min(Math.max(8, rect.left), Math.max(8, vw - ancho - 8));
      let top = rect.bottom + 6;
      if (top + alto > vh - 8) {
        const arriba = rect.top - alto - 6;
        if (arriba >= 8) top = arriba;
        else {
          // No entra ni abajo ni arriba: al costado, para no tapar el casillero.
          top = Math.min(Math.max(8, rect.top - 40), Math.max(8, vh - 8 - alto));
          left = rect.right + 6 + ancho <= vw - 8 ? rect.right + 6 : Math.max(8, rect.left - ancho - 6);
        }
      }
      setPos((prev) => (prev && prev.left === left && prev.top === top ? prev : { left, top }));
    };
    ubicar();
    const ro = new ResizeObserver(ubicar);
    ro.observe(el);
    return () => ro.disconnect();
  }, [rect, ancho]);
  useEffect(() => {
    const tecla = (e) => { if (e.key === "Escape") onCerrar(); };
    const fuera = (e) => { if (ref.current && !ref.current.contains(e.target) && !e.target.closest?.(".pz-cas, .pz-ag-barco, .pz-barco button, .ui-confirm-fondo")) onCerrar(); };
    // Si la página se mueve, el casillero ya no está donde apunta el globo.
    const scroll = (e) => { if (ref.current && !ref.current.contains(e.target)) onCerrar(); };
    window.addEventListener("keydown", tecla);
    document.addEventListener("mousedown", fuera);
    window.addEventListener("scroll", scroll, true);
    return () => {
      window.removeEventListener("keydown", tecla);
      document.removeEventListener("mousedown", fuera);
      window.removeEventListener("scroll", scroll, true);
    };
  }, [onCerrar]);
  return { ref, style: pos ? { left: pos.left, top: pos.top, width: ancho } : { left: -9999, top: 0, width: ancho, visibility: "hidden" } };
}

function Detalle({ obra, columna, c, items, tambien = [], rect, editable, onEstado, onAbrirLista, onCopiar, onCerrar }) {
  const { ref, style } = useUbicar(rect, 360, onCerrar);
  const notaGuardada = c.estado?.nota || "";
  const [nota, setNota] = useState(notaGuardada);
  const [notaPrev, setNotaPrev] = useState(notaGuardada);
  if (notaGuardada !== notaPrev) { setNotaPrev(notaGuardada); setNota(notaGuardada); }
  const [todos, setTodos] = useState(false);
  const [todosTambien, setTodosTambien] = useState(false);
  const actual = ESTADOS[c.clave] ? c.clave : null;
  const pend = !actual ? PENDIENTES[c.clave] : null;
  const visibles = items ? (todos ? items : items.slice(0, ITEMS_EN_DETALLE)) : [];

  function setCampo(campo, valor) {
    if (!actual) return;
    onEstado({ estado: actual, [campo]: valor || null });
  }

  return createPortal(
    <div className="pz-pop-fondo">
      <style href="klasea-pizarra" precedence="default">{CSS_PIZARRA}</style>
      <div ref={ref} className="pz-pop cmp-ambito" style={style} role="dialog" aria-label={`${columna.nombre} · ${obra.codigo}`}>
        <header className="pz-pop-cab">
          <div style={{ minWidth: 0 }}>
            <div className="pz-pop-tit">{columna.nombre} <span className="mono">· {obra.codigo}</span></div>
            <div className="pz-pop-sub">
              {c.fecha ? <>Pedir antes del <b className="mono">{dm(c.fecha)}</b> · {diasTexto(c.dias)}</> : c.clave === "sin_desmolde" || !obra.desmolde ? "El barco no tiene desmolde cargado" : "Sin semana cargada para esta línea"}
            </div>
            {c.semana != null && <div className="pz-pop-sub">{semanaEnPalabras(c.semana)}{obra.desmolde && <> · desmolde <span className="mono">{dm(obra.desmolde)}</span></>}</div>}
          </div>
          <button type="button" className="cmp-btn-ic" onClick={onCerrar} aria-label="Cerrar"><X size={15} /></button>
        </header>

        {pend && <div className="pz-pop-pend" data-tono={pend.tono}>{c.clave === "confirmar" ? "Barco desmoldado hace rato: confirmá si ya está y marcalo recibido" : pend.label}</div>}

        <div className="pz-pop-estados" role="radiogroup" aria-label="Estado">
          {ORDEN_ESTADOS.map((k) => (
            <button
              key={k}
              type="button"
              role="radio"
              aria-checked={actual === k}
              className={actual === k ? "on" : ""}
              data-tono={ESTADOS[k].tono}
              disabled={!editable}
              onClick={() => onEstado(actual === k ? null : { estado: k })}
            >
              {ESTADOS[k].label}
            </button>
          ))}
        </div>

        {actual && actual !== "no_va" && (
          <div className="pz-pop-campos">
            <label>
              <span>Pedido el</span>
              <input className="ui-input" type="date" value={c.estado?.fecha_pedido || ""} disabled={!editable} onChange={(e) => setCampo("fecha_pedido", e.target.value)} />
            </label>
            <label>
              <span>{actual === "recibido" ? "Llegó" : "Llega"}</span>
              <input className="ui-input" type="date" value={c.estado?.fecha_llegada || ""} disabled={!editable} onChange={(e) => setCampo("fecha_llegada", e.target.value)} />
            </label>
          </div>
        )}
        {actual && (
          <label className="pz-pop-nota">
            <span>Nota</span>
            <input
              className="ui-input"
              value={nota}
              disabled={!editable}
              onChange={(e) => setNota(e.target.value)}
              onBlur={() => { if ((nota || "") !== (c.estado?.nota || "")) setCampo("nota", nota.trim()); }}
              onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }}
            />
          </label>
        )}

        <div className="pz-pop-items">
          {items == null ? (
            <div className="pz-pop-dim"><LoaderCircle size={12} className="spin" /> Contando lo que falta en la lista</div>
          ) : items.length === 0 ? (
            <div className="pz-pop-dim">Nada pendiente en la lista del barco para {columna.tipo === "proveedor" ? "este proveedor" : "este rubro"}.</div>
          ) : (
            <>
              <div className="pz-pop-items-cab">
                <span><b className="mono">{items.length}</b> {items.length === 1 ? "renglón pendiente" : "renglones pendientes"} en la lista</span>
                <button type="button" className="ui-btn ui-btn-suave chico" onClick={() => onCopiar(items)}><Copy size={12} /> Copiar</button>
              </div>
              <button type="button" className="ui-btn ui-btn-primario pz-pop-lista" onClick={() => onAbrirLista(items)}>
                <ListChecks size={14} /> Abrir en la lista con los {items.length} tildados
              </button>
              <ul>
                {visibles.map((x) => (
                  <li key={`${x.filaId}|${x.material_id}`}>
                    <span className="mono">{fmtCant(x.cantidad)}</span>
                    <span title={x.descripcion}>{x.descripcion}</span>
                  </li>
                ))}
              </ul>
              {items.length > visibles.length && <button type="button" className="cmp-link" onClick={() => setTodos(true)}>Ver los {items.length}</button>}
            </>
          )}
        </div>

        {items != null && tambien.length > 0 && (
          <div className="pz-pop-items pz-pop-tambien">
            <div className="pz-pop-items-cab">
              <span>{columna.nombre} también vende <b className="mono">{tambien.length}</b> {tambien.length === 1 ? "renglón" : "renglones"} que hoy van a otro proveedor</span>
            </div>
            <ul>
              {(todosTambien ? tambien : tambien.slice(0, ITEMS_EN_DETALLE)).map((x) => (
                <li key={`${x.filaId}|${x.material_id}`}>
                  <span className="mono">{fmtCant(x.cantidad)}</span>
                  <span title={`${x.descripcion} · principal ${x.proveedor || "sin proveedor"}`}>{x.descripcion} <em>· {x.proveedor || "sin proveedor"}</em></span>
                </li>
              ))}
            </ul>
            {tambien.length > ITEMS_EN_DETALLE && !todosTambien && <button type="button" className="cmp-link" onClick={() => setTodosTambien(true)}>Ver los {tambien.length}</button>}
            <div className="pz-pop-dim">En la lista del barco aparecen sin tildar, marcados como alternativo. Si se compran acá, «Comprar en {columna.nombre}» los pasa.</div>
          </div>
        )}
      </div>
    </div>,
    document.body,
  );
}

function MenuFila({ obra, columnas, celdaDe, rect, editable, onMarcar, onCerrar }) {
  const { ref, style } = useUbicar(rect, 300, onCerrar);
  const cuenta = (claves) => columnas.filter((col) => claves.includes(celdaDe(obra, col).clave)).length;
  const nConfirmar = cuenta(["confirmar"]);
  const nVencido = cuenta(["vencido", "confirmar"]);
  const resumen = Object.entries(columnas.reduce((acc, col) => {
    const k = celdaDe(obra, col).clave;
    if (k) acc[k] = (acc[k] || 0) + 1;
    return acc;
  }, {}));
  return createPortal(
    <div className="pz-pop-fondo">
      <style href="klasea-pizarra" precedence="default">{CSS_PIZARRA}</style>
      <div ref={ref} className="pz-pop cmp-ambito" style={style} role="dialog" aria-label={obra.codigo}>
        <header className="pz-pop-cab">
          <div>
            <div className="pz-pop-tit mono">{obra.codigo}</div>
            <div className="pz-pop-sub">{obra.desmolde ? <>Desmolde {obra.desmoldeReal ? "" : "estimado "}<span className="mono">{dm(obra.desmolde)}</span></> : "Sin desmolde cargado"}</div>
          </div>
          <button type="button" className="cmp-btn-ic" onClick={onCerrar} aria-label="Cerrar"><X size={15} /></button>
        </header>
        <div className="pz-pop-resumen">
          {resumen.map(([k, n]) => {
            const def = ESTADOS[k] || PENDIENTES[k];
            return def ? <span key={k} className="cmp-estado" data-tono={def.tono}>{def.label} <b className="mono">{n}</b></span> : null;
          })}
        </div>
        {editable && (
          <div className="pz-pop-acciones">
            <button type="button" className="ui-btn ui-btn-suave" disabled={!nConfirmar} onClick={() => onMarcar(["confirmar"])}>
              <CheckCheck size={14} /> Recibido lo viejo ({nConfirmar})
            </button>
            <button type="button" className="ui-btn ui-btn-suave" disabled={!nVencido} onClick={() => onMarcar(["vencido", "confirmar"])}>
              <CheckCheck size={14} /> Recibido todo lo vencido ({nVencido})
            </button>
          </div>
        )}
      </div>
    </div>,
    document.body,
  );
}

/* ── Columnas: armar la pizarra a medida ── */

function CampoSemana({ valor, onGuardar, deshabilitado, placeholder }) {
  const texto = valor == null ? "" : String(valor).replace(".", ",");
  const [draft, setDraft] = useState(texto);
  const [prev, setPrev] = useState(texto);
  if (texto !== prev) { setPrev(texto); setDraft(texto); }
  function guardar() {
    const t = draft.trim().replace(",", ".");
    const nuevo = t === "" ? null : Math.round(Number(t) * 2) / 2;
    if (nuevo != null && (!Number.isFinite(nuevo) || nuevo < -52 || nuevo > 104)) { setDraft(valor == null ? "" : String(valor)); return; }
    if (nuevo === (valor ?? null)) return;
    onGuardar(nuevo);
  }
  return (
    <input
      className="ui-input pz-num mono"
      inputMode="decimal"
      value={draft}
      placeholder={placeholder}
      disabled={deshabilitado}
      onChange={(e) => setDraft(e.target.value)}
      onBlur={guardar}
      onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }}
    />
  );
}

function ConfigColumnas({ columnas, semanas, lineas, sugerencias, onCerrar, onCambio, conGuardado, setDatos }) {
  const toast = useToast();
  const confirm = useConfirm();
  const [nueva, setNueva] = useState({ nombre: "", tipo: "proveedor", semana: "" });
  const [creando, setCreando] = useState(false);
  const listaId = useId();
  const opciones = nueva.tipo === "proveedor" ? sugerencias.proveedores : sugerencias.rubros;

  function semanaLocal(columnaId, linea, semana) {
    setDatos((prev) => {
      const map = new Map(prev.semanas);
      const k = `${columnaId}|${linea}`;
      if (semana == null) map.delete(k); else map.set(k, semana);
      return { ...prev, semanas: map };
    });
  }

  function columnaLocal(id, cambios) {
    setDatos((prev) => ({ ...prev, columnas: prev.columnas.map((c) => (c.id === id ? { ...c, ...cambios } : c)) }));
  }

  async function guardarSem(col, linea, semana) {
    const antes = semanas.get(`${col.id}|${linea}`) ?? null;
    semanaLocal(col.id, linea, semana);
    try { await conGuardado(() => guardarSemana(col.id, linea, semana)); } catch (e) {
      semanaLocal(col.id, linea, antes);
      toast.error(e?.message || "No se pudo guardar.");
    }
  }

  async function cambiarColumna(col, cambios) {
    const antes = Object.fromEntries(Object.keys(cambios).map((k) => [k, col[k]]));
    columnaLocal(col.id, cambios);
    try { await conGuardado(() => actualizarColumna(col.id, cambios)); } catch (e) {
      columnaLocal(col.id, antes);
      toast.error(e?.message || "No se pudo guardar.");
    }
  }

  async function mover(idx, dir) {
    const ids = columnas.map((c) => c.id);
    const j = idx + dir;
    if (j < 0 || j >= ids.length) return;
    [ids[idx], ids[j]] = [ids[j], ids[idx]];
    setDatos((prev) => ({ ...prev, columnas: ids.map((id, i) => ({ ...prev.columnas.find((c) => c.id === id), orden: i + 1 })) }));
    try { await conGuardado(() => guardarOrden(ids)); } catch (e) { toast.error(e?.message || "No se pudo guardar el orden."); onCambio(); }
  }

  async function quitar(col) {
    const ok = await confirm({
      title: `Quitar ${col.nombre}`,
      message: "Sale de la pizarra. Lo marcado en sus casilleros queda guardado por si se vuelve a agregar.",
      confirmLabel: "Quitar",
      tone: "danger",
    });
    if (!ok) return;
    setDatos((prev) => ({ ...prev, columnas: prev.columnas.filter((c) => c.id !== col.id) }));
    try { await conGuardado(() => actualizarColumna(col.id, { activo: false })); } catch (e) { toast.error(e?.message || "No se pudo quitar."); onCambio(); }
  }

  async function agregar(e) {
    e.preventDefault();
    const nombre = nueva.nombre.trim();
    if (!nombre) return;
    if (columnas.some((c) => c.nombre.trim().toLowerCase() === nombre.toLowerCase())) { toast.error(`${nombre} ya está en la pizarra.`); return; }
    const t = nueva.semana.trim().replace(",", ".");
    const semana = t === "" ? null : Number(t);
    if (semana != null && (!Number.isFinite(semana) || semana < -52 || semana > 104)) { toast.error("La semana va de −52 a 104."); return; }
    setCreando(true);
    try {
      const col = await conGuardado(() => crearColumna({ nombre, tipo: nueva.tipo, semana, orden: columnas.length + 1 }));
      setDatos((prev) => {
        const map = new Map(prev.semanas);
        if (semana != null) map.set(`${col.id}|*`, semana);
        return { ...prev, columnas: [...prev.columnas, col], semanas: map };
      });
      setNueva((n) => ({ ...n, nombre: "", semana: "" }));
      toast.success(`${nombre} agregado a la pizarra.`);
    } catch (err) {
      toast.error(err?.message || "No se pudo agregar.");
    } finally {
      setCreando(false);
    }
  }

  function toggleLinea(col, l) {
    const actual = Array.isArray(col.lineas) ? col.lineas : [];
    const sig = actual.includes(l) ? actual.filter((x) => x !== l) : [...actual, l];
    cambiarColumna(col, { lineas: sig.length ? sig : null });
  }

  return (
    <Modal
      xl
      icono={Settings2}
      titulo="Columnas de la pizarra"
      sub="Semana de pedido contada desde el desmolde: −4 es un mes antes, 0 la semana del desmolde. La de una línea manda sobre la general."
      onCerrar={onCerrar}
    >
      <style href="klasea-pizarra" precedence="default">{CSS_PIZARRA}</style>
      <form className="pz-nueva" onSubmit={agregar}>
        <div className="cmp-seg" role="radiogroup" aria-label="Tipo">
          {[["proveedor", "Proveedor"], ["rubro", "Rubro"]].map(([k, l]) => (
            <button key={k} type="button" role="radio" aria-checked={nueva.tipo === k} className={nueva.tipo === k ? "on" : ""} onClick={() => setNueva((n) => ({ ...n, tipo: k }))}>{l}</button>
          ))}
        </div>
        <label className="pz-nueva-campo">
          <span>{nueva.tipo === "proveedor" ? "Proveedor" : "Rubro"}</span>
          <input className="ui-input" list={listaId} value={nueva.nombre} onChange={(e) => setNueva((n) => ({ ...n, nombre: e.target.value }))} />
          <datalist id={listaId}>{opciones.map((o) => <option key={o} value={o} />)}</datalist>
        </label>
        <label className="pz-nueva-campo chico">
          <span>Semana</span>
          <input className="ui-input mono" inputMode="decimal" value={nueva.semana} onChange={(e) => setNueva((n) => ({ ...n, semana: e.target.value }))} />
        </label>
        <button type="submit" className="ui-btn ui-btn-primario" disabled={creando || !nueva.nombre.trim()}>
          {creando ? <LoaderCircle size={14} className="spin" /> : <Plus size={14} />} Agregar
        </button>
      </form>

      <div className="pz-scroll pz-config">
        <table className="pz-cfg">
          <thead>
            <tr>
              <th />
              <th>Nombre</th>
              <th>Corto</th>
              <th>Tipo</th>
              <th>Líneas</th>
              <th className="c">Todas</th>
              {lineas.map((l) => <th key={l} className="c">{etiquetaLinea(l)}</th>)}
              <th />
            </tr>
          </thead>
          <tbody>
            {columnas.map((col, idx) => (
              <tr key={col.id}>
                <td className="pz-cfg-orden">
                  <button type="button" className="cmp-btn-ic" disabled={idx === 0} onClick={() => mover(idx, -1)} aria-label="Subir"><ArrowUp size={13} /></button>
                  <button type="button" className="cmp-btn-ic" disabled={idx === columnas.length - 1} onClick={() => mover(idx, 1)} aria-label="Bajar"><ArrowDown size={13} /></button>
                </td>
                <td><CampoTexto valor={col.nombre} onGuardar={(v) => v && cambiarColumna(col, { nombre: v })} ancho={170} /></td>
                <td><CampoTexto valor={col.corto || ""} onGuardar={(v) => cambiarColumna(col, { corto: v || null })} ancho={110} /></td>
                <td>
                  <select className="ui-input pz-sel" value={col.tipo} onChange={(e) => cambiarColumna(col, { tipo: e.target.value })}>
                    <option value="proveedor">Proveedor</option>
                    <option value="rubro">Rubro</option>
                  </select>
                </td>
                <td>
                  <div className="pz-cfg-lineas">
                    {lineas.map((l) => {
                      const on = Array.isArray(col.lineas) && col.lineas.includes(l);
                      return <button key={l} type="button" className={on ? "on" : ""} onClick={() => toggleLinea(col, l)} title={on ? "Quitar" : "Sólo estas líneas"}>{etiquetaLinea(l)}</button>;
                    })}
                    {!col.lineas?.length && <span className="pz-pop-dim">todas</span>}
                  </div>
                </td>
                <td className="c"><CampoSemana valor={semanas.get(`${col.id}|*`) ?? null} onGuardar={(v) => guardarSem(col, "*", v)} /></td>
                {lineas.map((l) => {
                  const aplicaL = !col.lineas?.length || col.lineas.includes(l);
                  return (
                    <td key={l} className="c">
                      <CampoSemana
                        valor={semanas.get(`${col.id}|${l}`) ?? null}
                        placeholder={aplicaL && semanas.has(`${col.id}|*`) ? String(semanas.get(`${col.id}|*`)).replace(".", ",") : ""}
                        deshabilitado={!aplicaL}
                        onGuardar={(v) => guardarSem(col, l, v)}
                      />
                    </td>
                  );
                })}
                <td><button type="button" className="cmp-btn-ic" onClick={() => quitar(col)} aria-label={`Quitar ${col.nombre}`} title="Quitar"><Trash2 size={14} /></button></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </Modal>
  );
}

function CampoTexto({ valor, onGuardar, ancho }) {
  const [draft, setDraft] = useState(valor);
  const [prev, setPrev] = useState(valor);
  if (valor !== prev) { setPrev(valor); setDraft(valor); }
  return (
    <input
      className="ui-input pz-txt"
      style={{ width: ancho }}
      value={draft}
      onChange={(e) => setDraft(e.target.value)}
      onBlur={() => { const v = draft.trim(); if (v !== valor) onGuardar(v); else setDraft(valor); }}
      onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); }}
    />
  );
}
