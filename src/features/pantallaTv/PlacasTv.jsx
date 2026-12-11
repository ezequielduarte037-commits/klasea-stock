// Las tres placas de la TV de Oficina Técnica, a 1920×1080 (la pantalla las escala).
// La tele es de 32" y se mira desde lejos: nada importante va por debajo de ~40 px
// y lo chico (proveedor, fuentes) no baja de 22 px. En la tele todo sale al 71 %.
import { Cielo, CieloPintado, Dibujo, FondoFeriadoFila, IconoClima } from "./FondosTv";
import { COLOR_FERIADO, fechaCorta, metros, PLEAMAR_ALTA, rangoCorto, tintaCielo } from "./logicaTv";

const GRIS = "#a3aab7", GRIS2 = "#7d8594", CLARO = "#c9ced8";
// Lo que se carga (el título del movimiento) va del mismo tamaño que la obra y casi blanco:
// en gris y más chico no se leía desde el fondo de la oficina.
const TITULO = "#dfe3ea";
const CLIMA_NOMBRE = { lluvia: "Lluvia", tormenta: "Tormenta", nublado: "Nublado", sol: "Soleado" };
// Aire Azimut (como Listas de compras): blanco, tres grises por opacidad y líneas finas.
const FONDO = "#0b0e14", BLANCO = "#ffffff", T2 = "rgba(255,255,255,0.74)", T3 = "rgba(255,255,255,0.52)", LINEA = "rgba(255,255,255,0.16)";

// Encabezado Azimut: rótulo chico espaciado, título fino en mayúsculas, ficha técnica y reloj.
function Encabezado({ rotulo, titulo, ficha = [], reloj }) {
  return (
    <header style={{ display: "flex", alignItems: "flex-end", justifyContent: "space-between", gap: 40, paddingBottom: 18, borderBottom: `1px solid ${LINEA}` }}>
      <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, minWidth: 0 }}>
        <div style={{ fontSize: 22, letterSpacing: ".32em", fontWeight: 500, color: T3 }}>{rotulo}</div>
        <h1 className="tvk-cortar" style={{ margin: 0, fontSize: 74, lineHeight: 1, fontWeight: 300, letterSpacing: ".14em" }}>{titulo}</h1>
      </div>
      <div className="tv-up" style={{ display: "flex", alignItems: "flex-end", gap: 40, flex: "none", animationDelay: ".1s" }}>
        {ficha.length > 0 && (
          <div style={{ display: "flex", borderLeft: `1px solid ${LINEA}` }}>
            {ficha.map(([k, v]) => (
              <div key={k} style={{ display: "flex", flexDirection: "column", gap: 6, padding: "0 30px", borderRight: `1px solid ${LINEA}` }}>
                <span style={{ fontSize: 20, letterSpacing: ".24em", color: T3 }}>{k}</span>
                <span className="tvk-num" style={{ fontSize: 38, fontWeight: 300, whiteSpace: "nowrap" }}>{v}</span>
              </div>
            ))}
          </div>
        )}
        <div className="tvk-num" style={{ fontSize: 118, lineHeight: 0.82, fontWeight: 200 }}>{reloj}</div>
      </div>
    </header>
  );
}

function Pie({ sigue, barra, derecha }) {
  return (
    <footer style={{ display: "flex", alignItems: "center", gap: 24, fontSize: 22, letterSpacing: ".18em", color: T3 }}>
      <span style={{ whiteSpace: "nowrap", fontWeight: 500 }}>{sigue}</span>
      <div style={{ flex: 1, height: 2, background: LINEA, overflow: "hidden" }}>
        <div className="tv-bar" style={{ height: "100%", background: BLANCO, animationDuration: `${barra}s` }} />
      </div>
      {derecha && <span style={{ whiteSpace: "nowrap", letterSpacing: ".06em" }}>{derecha}</span>}
    </footer>
  );
}

const Alerta = ({ tam = 30, color = "#67e8f9" }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}><circle cx="12" cy="12" r="10" /><path d="M12 8v4" /><path d="M12 16h.01" /></svg>
);

const Aviso = ({ texto, tam = 28 }) => (
  <div style={{ display: "flex", gap: 12, alignItems: "flex-start", padding: "14px 18px", borderRadius: 3, background: "rgba(167,139,250,0.10)", border: "1px solid rgba(196,181,253,0.4)", color: "#e9e3ff", fontSize: tam, lineHeight: 1.3 }}>
    <Alerta tam={tam + 4} color="#c4b5fd" />
    <span>{texto}</span>
  </div>
);

const Olas = ({ tam = 30 }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke="#67e8f9" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}><path d="M2 9c.6.5 1.2 1 2.5 1C7 10 7 8 9.5 8c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /><path d="M2 16c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /></svg>
);

const Flecha = ({ baja, tam = 40 }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" style={{ transform: baja ? "none" : "rotate(180deg)", flex: "none" }}><path d="M12 5v14" /><path d="m19 12-7 7-7-7" /></svg>
);

// ─────────────────────────── Próximos días: una franja de cielo por día ───────────────────────────
// Modelo «cada día con su cielo» (11/12): aire Azimut (títulos finos, rótulos espaciados,
// líneas finas) y cada fila pintada con el cielo de su pronóstico, que se abre a la derecha.
export function PlacaSemana({ dias, reloj, sigue, barra }) {
  const total = dias.reduce((a, d) => a + d.movs.length, 0);
  return (
    <div style={{ width: 1920, height: 1080, padding: "44px 60px 30px", display: "flex", flexDirection: "column", gap: 14, background: FONDO, overflow: "hidden" }}>
      <Encabezado rotulo="KLASE A · LOGÍSTICA" titulo="PRÓXIMOS DÍAS" reloj={reloj}
        ficha={[["SEMANA", rangoCorto(dias.map((d) => d.fecha))], ["MOVIMIENTOS", total]]} />
      <main style={{ flex: 1, minHeight: 0, display: "flex", flexDirection: "column", gap: 12 }}>
        {dias.map((d, i) => <FilaDia key={d.fecha} d={d} i={i} />)}
      </main>
      <Pie sigue={sigue} barra={barra} derecha="Clima: Open-Meteo · Río: Hidrografía Naval" />
    </div>
  );
}

const VELO = "linear-gradient(90deg, rgba(9,12,18,0.94) 0%, rgba(9,12,18,0.9) 60%, rgba(9,12,18,0.35) 74%, rgba(9,12,18,0) 82%)";

function FilaDia({ d, i }) {
  const n = d.movs.length;
  const fer = d.feriado;
  const colorFer = fer ? COLOR_FERIADO[fer.animacion] : null;
  const tag = fer ? "FERIADO" : d.esHoy ? "HOY" : d.largo.toUpperCase();
  const oscuro = "#0b0e14";
  // Dos movimientos como mucho: con tres no entra el título. Si hay más, «+N» y el día
  // tiene su propia placa (MOVIMIENTOS_DIA_CARGADO).
  const visibles = n > 2 ? d.movs.slice(0, 2) : d.movs;
  const tipo = d.clima?.tipo;
  const tinta = d.clima ? tintaCielo(tipo) : BLANCO;
  const sombra = tinta === BLANCO ? "0 2px 12px rgba(0,0,0,0.45)" : "none";
  const alta = d.plea && d.plea.altura >= PLEAMAR_ALTA;
  return (
    <section className="tv-slide" style={{ position: "relative", flex: n || fer ? "1.55 1 0" : "1 1 0", minHeight: 150, borderRadius: 3, overflow: "hidden", animationDelay: `${0.15 + i * 0.08}s` }}>
      <CieloPintado tipo={tipo} intensidad={d.clima?.lluvia} semilla={d.num} />
      <div style={{ position: "absolute", inset: 0, background: VELO }} />
      {fer && <FondoFeriadoFila tipo={fer.animacion} w={1800} h={200} />}
      <div style={{ position: "relative", height: "100%", display: "grid", gridTemplateColumns: "250px minmax(0, 1fr) 400px" }}>
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center", gap: 8, padding: "0 26px", minWidth: 0, ...(d.esHoy ? { background: BLANCO, color: oscuro } : { borderRight: `1px solid ${LINEA}` }) }}>
          <span style={{ fontSize: 22, letterSpacing: ".3em", fontWeight: 600, color: fer ? colorFer : d.esHoy ? oscuro : T3 }}>{tag}</span>
          <span style={{ fontSize: 56, lineHeight: 1, fontWeight: 300, letterSpacing: ".03em", whiteSpace: "nowrap" }}>{d.corto.toUpperCase()} {d.num}</span>
          {fer && n > 0 && <span className="tvk-cortar" style={{ fontSize: 22, color: d.esHoy ? oscuro : colorFer }}>{fer.nombre}</span>}
          {!fer && d.noLaborable && <span className="tvk-cortar" style={{ fontSize: 22, color: d.esHoy ? oscuro : T2 }}>No laborable</span>}
          {d.avisoCorto && <span style={{ display: "flex", alignItems: "center", gap: 8, marginTop: 2, fontSize: 21, fontWeight: 600, whiteSpace: "nowrap", color: d.esHoy ? "#6d28d9" : "#c4b5fd" }}><Alerta tam={24} color={d.esHoy ? "#6d28d9" : "#c4b5fd"} />{d.avisoCorto}</span>}
        </div>

        <div style={{ display: "flex", alignItems: "stretch", padding: "14px 0", minWidth: 0 }}>
          {fer && !n && (
            <div className="tv-up" style={{ display: "flex", alignItems: "center", gap: 22, padding: "0 30px", animationDelay: ".9s" }}>
              <span style={{ fontSize: 52, fontWeight: 300, letterSpacing: ".04em" }}>{fer.nombre}</span>
              <span style={{ fontSize: 22, letterSpacing: ".24em", color: T2 }}>NO SE TRABAJA</span>
            </div>
          )}
          {visibles.map((m, j) => <MovimientoFila key={m.id || j} m={m} solo={n === 1} ultimo={j === visibles.length - 1 && n <= 2} delay={0.7 + i * 0.08 + j * 0.08} />)}
          {n > visibles.length && (
            <div style={{ alignSelf: "center", display: "flex", flexDirection: "column", alignItems: "center", padding: "0 26px", whiteSpace: "nowrap" }}>
              <span style={{ fontSize: 48, fontWeight: 300 }}>+{n - visibles.length}</span>
              <span style={{ fontSize: 19, letterSpacing: ".18em", color: T3 }}>{n - visibles.length === 1 ? "MOVIMIENTO MÁS" : "MOVIMIENTOS MÁS"}</span>
            </div>
          )}
          {!n && !fer && <div style={{ alignSelf: "center", padding: "0 30px", fontSize: 24, letterSpacing: ".3em", color: T3 }}>SIN MOVIMIENTOS</div>}
        </div>

        <div className="tvk-num" style={{ display: "flex", flexDirection: "column", justifyContent: "center", alignItems: "flex-end", gap: 2, padding: "0 28px", color: tinta, textShadow: sombra, whiteSpace: "nowrap" }}>
          {d.clima ? <>
            <div style={{ fontSize: 62, lineHeight: 1, fontWeight: 300 }}>{d.clima.max}°</div>
            <div style={{ fontSize: 26, fontWeight: 500 }}>{CLIMA_NOMBRE[tipo]} · {d.clima.lluvia} % de lluvia</div>
          </> : <div style={{ fontSize: 24, letterSpacing: ".2em", color: T2 }}>SIN PRONÓSTICO</div>}
          {d.plea && <div style={{ fontSize: 26, fontWeight: alta ? 600 : 400 }}>{alta ? "Pleamar alta" : "Pleamar"} {d.plea.hora} · <b style={{ fontWeight: 600 }}>{metros(d.plea.altura)} m</b></div>}
        </div>
      </div>
    </section>
  );
}

function MovimientoFila({ m, solo, ultimo, delay }) {
  return (
    <div className="tv-up" style={{ flex: "1 1 0", minWidth: 0, maxWidth: solo ? 1100 : 620, display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "0 30px", borderRight: ultimo ? "none" : `1px solid ${LINEA}`, animationDelay: `${delay}s`, opacity: m.realizado ? 0.5 : 1 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
        <span className="tvk-num" style={{ fontSize: 50, lineHeight: 1, fontWeight: 300 }}>{m.hora}</span>
        <Dibujo tipo={m.dibujo} ancho={84} />
      </div>
      <div className="tvk-cortar" style={{ fontSize: 40, lineHeight: 1.12 }}>
        <span style={{ fontWeight: 600 }}>{m.obra || m.titulo}</span>{m.obra && <span style={{ fontWeight: 400 }}> {m.titulo}</span>}
      </div>
      <div style={{ display: "flex", alignItems: "baseline", gap: 16, minWidth: 0 }}>
        <span className="tvk-cortar" style={{ flex: 1, minWidth: 0, fontSize: 25, color: m.union ? "#c4b5fd" : T2 }}>{m.union || m.recursos}{solo && !m.union && m.ruta && <span> · {m.ruta}</span>}</span>
        <span style={{ flex: "none", display: "inline-flex", alignItems: "center", gap: 9, fontSize: 20, letterSpacing: ".16em", fontWeight: 600, color: m.estadoColor, whiteSpace: "nowrap" }}>
          <span style={{ width: 10, height: 10, borderRadius: "50%", background: m.estadoColor }} />{m.estado.toUpperCase()}
        </span>
      </div>
    </div>
  );
}

// ─────────────────────────── Un día ───────────────────────────
const pctHora = (min) => Math.max(0, Math.min(100, (min - 420) / 720 * 100));

export function PlacaDia({ d, reloj, ahoraMin, sigue, barra, rio }) {
  const movs = d.movs;
  const compacto = movs.length > 3;
  const maxFilas = 6;
  const visibles = movs.length > maxFilas ? movs.slice(0, maxFilas - 1) : movs;
  const proximo = d.esHoy ? movs.find((m) => m.min != null && m.min > ahoraMin) : null;
  const horas = Array.from({ length: 7 }, (_, i) => ({ pct: i / 6 * 100, txt: String(7 + i * 2).padStart(2, "0") }));
  const conHora = movs.filter((m) => m.min != null);
  const titulo = d.esHoy ? "HOY" : `${d.largo.toUpperCase()} ${d.num}`;
  const fmtFalta = (x) => (x >= 60 ? `en ${Math.floor(x / 60)} h ${String(x % 60).padStart(2, "0")}` : `en ${x} min`);
  return (
    <div style={{ width: 1920, height: 1080, padding: "44px 60px 30px", display: "flex", flexDirection: "column", gap: 22, background: FONDO, overflow: "hidden", position: "relative" }}>
      <Encabezado rotulo="KLASE A · LOGÍSTICA" titulo={titulo} reloj={reloj} ficha={[["FECHA", fechaCorta(d.fecha)], ["MOVIMIENTOS", movs.length]]} />

      <section className="tv-fade" style={{ position: "relative", height: 70, flex: "none", animationDelay: ".2s" }}>
        <div style={{ position: "absolute", left: 0, right: 0, top: 24, height: 3, background: "rgba(160,176,210,0.16)" }} />
        {d.esHoy && <div className="tv-fill" style={{ position: "absolute", left: 0, top: 24, height: 3, width: `${pctHora(ahoraMin)}%`, background: "linear-gradient(90deg,#1d4ed8,#7eb3ff)", animationDelay: ".3s" }} />}
        {horas.map((h, k) => (
          <div key={h.txt}>
            <div className="tvk-num" style={{ position: "absolute", left: `${h.pct}%`, top: 40, transform: k === 0 ? "none" : k === horas.length - 1 ? "translateX(-100%)" : "translateX(-50%)", fontSize: 26, color: GRIS, whiteSpace: "nowrap" }}>{h.txt} h</div>
            <div style={{ position: "absolute", left: `${h.pct}%`, top: 18, width: 2, height: 14, background: "rgba(160,176,210,0.3)" }} />
          </div>
        ))}
        {conHora.map((m, i) => (
          <div key={m.id || i} className="tv-up" style={{ position: "absolute", left: `${pctHora(m.min)}%`, top: i > 0 && conHora[i - 1].min === m.min ? 0 : 13, width: 24, height: 24, marginLeft: -12, borderRadius: "50%", background: m.color, boxShadow: "0 0 0 5px #08090d", animationDelay: `${0.6 + i * 0.12}s` }} />
        ))}
        {d.esHoy && (
          <div style={{ position: "absolute", left: `${pctHora(ahoraMin)}%`, top: 0, width: 0, height: 50 }}>
            <div className="tv-ring" style={{ position: "absolute", left: -14, top: 11, width: 28, height: 28, borderRadius: "50%", border: "3px solid #7eb3ff" }} />
            <div style={{ position: "absolute", left: -10, top: 15, width: 20, height: 20, borderRadius: "50%", background: "#eef1f6", boxShadow: "0 0 0 6px rgba(126,179,255,0.35)" }} />
          </div>
        )}
      </section>

      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "minmax(0, 2.3fr) minmax(0, 1fr)", gap: 36 }}>
        <div style={{ display: "flex", flexDirection: "column", gap: compacto ? 10 : 16, minHeight: 0 }}>
          {visibles.map((m, i) => {
            const d2 = d.esHoy && m.min != null ? m.min - ahoraMin : null;
            const enCurso = d2 != null && d2 <= 0 && d2 > -180;
            const esProx = proximo && m.id === proximo.id;
            const marca = enCurso ? "En curso" : esProx ? `Próximo · ${fmtFalta(d2)}` : "";
            const resaltar = enCurso || esProx;
            const pasado = (d2 != null && d2 <= -180) || m.realizado;
            return (
              <article key={m.id || i} className="tv-up" style={{ flex: compacto ? "1 1 0" : "none", minHeight: 0, display: "grid", gridTemplateColumns: compacto ? "150px 100px minmax(0, 1fr) auto" : "190px 140px minmax(0, 1fr) auto", gap: 22, alignItems: "center", padding: compacto ? "6px 24px 6px 20px" : "20px 28px 20px 24px", borderRadius: 3, background: resaltar ? "rgba(255,255,255,0.07)" : "transparent", borderBottom: `1px solid ${LINEA}`, animationDelay: `${0.45 + i * 0.1}s`, opacity: pasado ? 0.45 : 1, overflow: "hidden" }}>
                <div className="tvk-num" style={{ fontSize: compacto ? 56 : 72, lineHeight: 1, fontWeight: 300 }}>{m.hora}</div>
                <Dibujo tipo={m.dibujo} ancho={compacto ? 100 : 140} />
                <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 42 : 50, fontWeight: 600, lineHeight: 1.1 }}>{m.obra || m.titulo}{m.obra && <span style={{ fontWeight: 400 }}> {m.titulo}</span>}</div>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 26 : 30, color: T2 }}>{m.recursos}{m.ruta && <span> · {m.ruta}</span>}</div>
                </div>
                <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
                  <span style={{ display: "inline-flex", alignItems: "center", gap: 10, fontSize: 22, letterSpacing: ".16em", fontWeight: 600, color: m.estadoColor, whiteSpace: "nowrap" }}><span style={{ width: 12, height: 12, borderRadius: "50%", background: m.estadoColor }} />{m.estado.toUpperCase()}</span>
                  {(marca || m.union) && <span style={{ fontSize: 26, color: marca ? BLANCO : "#c4b5fd", fontWeight: marca ? 500 : 400, whiteSpace: "nowrap" }}>{marca || m.union}</span>}
                </div>
              </article>
            );
          })}
          {movs.length > visibles.length && <div style={{ fontSize: 32, color: CLARO, padding: "2px 6px" }}>+{movs.length - visibles.length} movimientos más</div>}
        </div>

        <aside style={{ display: "flex", flexDirection: "column", gap: 20, minHeight: 0 }}>
          <div className="tv-up tvk-num" style={{ position: "relative", overflow: "hidden", minHeight: 210, borderRadius: 3, animationDelay: ".35s" }}>
            <CieloPintado tipo={d.clima?.tipo} intensidad={Math.max(60, d.clima?.lluvia || 0)} semilla={9} solX="80%" />
            <div style={{ position: "relative", display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "26px 30px", color: d.clima ? tintaCielo(d.clima.tipo) : BLANCO, textShadow: d.clima && tintaCielo(d.clima.tipo) === BLANCO ? "0 2px 12px rgba(0,0,0,0.45)" : "none", whiteSpace: "nowrap" }}>
              {d.clima ? <>
                <div style={{ fontSize: 76, lineHeight: 1, fontWeight: 300 }}>{d.clima.max}° <span style={{ fontSize: 44, opacity: 0.75 }}>/ {d.clima.min}°</span></div>
                <div style={{ fontSize: 30, fontWeight: 500 }}>{CLIMA_NOMBRE[d.clima.tipo]} · {d.clima.lluvia} % de lluvia</div>
                <div style={{ fontSize: 30 }}>Viento {Math.round(d.clima.viento)} km/h</div>
              </> : <div style={{ fontSize: 26, letterSpacing: ".2em" }}>SIN PRONÓSTICO</div>}
            </div>
          </div>
          {d.aviso && <div className="tv-up" style={{ animationDelay: ".5s" }}><Aviso texto={d.aviso} tam={30} /></div>}
          <TarjetaRio d={d} rio={rio} />
        </aside>
      </main>
      <Pie sigue={sigue} barra={barra} />
    </div>
  );
}

function TarjetaRio({ d, rio }) {
  const actual = d.esHoy ? rio?.actual : null;
  const baja = rio?.tendencia?.direccion === "baja";
  return (
    <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 12, padding: "22px 26px", borderRadius: 3, background: "rgba(255,255,255,0.04)", border: `1px solid ${LINEA}`, animationDelay: ".65s" }}>
      <div style={{ fontSize: 22, letterSpacing: ".3em", color: T3, fontWeight: 500 }}>{actual ? "RÍO AHORA" : "PLEAMAR"}</div>
      {actual ? (
        <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
          <div className="tvk-num" style={{ fontSize: 96, lineHeight: 1, fontWeight: 300 }}>{metros(actual.altura)}<span style={{ fontSize: 40, color: GRIS }}> m</span></div>
          {rio?.tendencia && <div style={{ display: "flex", alignItems: "center", gap: 6, fontSize: 30, color: baja ? "#a78bfa" : "#67e8f9", fontWeight: 500 }}>
            <Flecha baja={baja} tam={40} /> {baja ? "Baja" : "Sube"}
          </div>}
        </div>
      ) : d.plea ? (
        <div style={{ display: "flex", alignItems: "baseline", gap: 16 }}>
          <div className="tvk-num" style={{ fontSize: 96, lineHeight: 1, fontWeight: 300 }}>{metros(d.plea.altura)}<span style={{ fontSize: 40, color: GRIS }}> m</span></div>
          <div className="tvk-num" style={{ fontSize: 34, color: "#67e8f9" }}>{d.plea.hora}</div>
        </div>
      ) : <div style={{ fontSize: 30, color: GRIS }}>Sin datos del SHN</div>}
      {actual && d.plea && (
        <div className="tvk-num" style={{ display: "flex", alignItems: "center", gap: 12, paddingTop: 10, borderTop: "1px solid rgba(160,176,210,0.14)", fontSize: 32 }}>
          <Olas tam={34} /> <span style={{ color: CLARO }}>Pleamar {d.plea.hora}</span> <span style={{ color: "#67e8f9" }}>{metros(d.plea.altura)} m</span>
        </div>
      )}
    </div>
  );
}

// ─────────────────────────── El río ───────────────────────────
export function PlacaRio({ rio, dias, reloj, hoy, sigue, barra }) {
  const serie = (rio?.serie || []).map((p) => ({ ...p, ts: new Date(p.t).getTime() })).filter((p) => !Number.isNaN(p.ts));
  const W = 1100, H = 640, PADL = 96, PADB = 54, PADT = 50;
  const t0 = serie[0]?.ts ?? 0, t1 = serie[serie.length - 1]?.ts ?? 1;
  const vmax = Math.max(2, ...serie.flatMap((p) => [p.medida ?? 0, p.tabla ?? 0])) + 0.2;
  const x = (ts) => PADL + (ts - t0) / Math.max(1, t1 - t0) * (W - PADL - 12);
  const y = (v) => PADT + (1 - v / vmax) * (H - PADT - PADB);
  const linea = (k) => serie.filter((p) => p[k] != null).map((p, i) => `${i ? "L" : "M"}${x(p.ts).toFixed(1)} ${y(p[k]).toFixed(1)}`).join(" ");
  const medidos = serie.filter((p) => p.medida != null);
  const ultimo = medidos[medidos.length - 1];
  const marcas = [];
  for (let v = 0; v <= vmax; v += 1) marcas.push(v);
  const horas = serie.filter((p) => new Date(p.ts).getMinutes() === 0 && new Date(p.ts).getHours() % 6 === 0);
  const pron = rio?.pronostico;
  const avisos = rio?.avisos || [];
  const actual = rio?.actual;
  const baja = rio?.tendencia?.direccion === "baja";
  const pleaPron = (pron?.extremos || []).find((e) => e.tipo === "PLEAMAR");
  const sobre = /\bMETROS?\b/i.test(pron?.correccion || "") && /SOBRE/i.test(pron?.correccion || "");
  const aviso = avisos.length ? avisos[0].texto : sobre ? "El SHN anuncia el río por encima de la tabla" : dias.map((d) => d.plea && d.plea.altura >= PLEAMAR_ALTA ? `Pleamar alta ${d.esHoy ? "hoy" : `el ${d.largo.toLowerCase()} ${d.num}`}: ${metros(d.plea.altura)} m` : "").find(Boolean) || "";
  return (
    <div style={{ width: 1920, height: 1080, padding: "44px 60px 30px", display: "flex", flexDirection: "column", gap: 24, background: FONDO, overflow: "hidden" }}>
      <Encabezado rotulo="KLASE A · EL RÍO" titulo="SAN FERNANDO" reloj={reloj} ficha={[["FECHA", fechaCorta(hoy)]]} />
      {aviso && <div className="tv-up" style={{ animationDelay: ".3s" }}><Aviso texto={aviso} tam={34} /></div>}
      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "minmax(0, 1.75fr) minmax(0, 1fr)", gap: 40 }}>
        <section className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, padding: "20px 24px 12px", borderRadius: 3, background: "rgba(255,255,255,0.03)", border: `1px solid ${LINEA}`, animationDelay: ".2s", minHeight: 0 }}>
          <div style={{ display: "flex", gap: 34, fontSize: 28, color: CLARO }}>
            <span><span style={{ display: "inline-block", width: 34, height: 5, background: "#7eb3ff", verticalAlign: "middle", marginRight: 10 }} />Medida</span>
            <span><span style={{ display: "inline-block", width: 34, borderTop: "3px dashed #c9ced8", verticalAlign: "middle", marginRight: 10 }} />Tabla</span>
          </div>
          {serie.length > 1 ? (
            <svg viewBox={`0 0 ${W} ${H}`} style={{ width: "100%", flex: 1, minHeight: 0 }} preserveAspectRatio="xMidYMid meet">
              {marcas.map((v) => <g key={v}><line x1={PADL} x2={W - 12} y1={y(v)} y2={y(v)} stroke="rgba(160,176,210,0.14)" /><text x={PADL - 14} y={y(v) + 10} textAnchor="end" fontSize="30" fill={GRIS} fontFamily="Outfit">{v} m</text></g>)}
              <line x1={PADL} x2={W - 12} y1={y(PLEAMAR_ALTA)} y2={y(PLEAMAR_ALTA)} stroke="rgba(103,232,249,0.4)" strokeWidth="2" strokeDasharray="3 8" />
              {horas.map((p) => <text key={p.ts} x={x(p.ts)} y={H - 12} textAnchor="middle" fontSize="30" fill={GRIS} fontFamily="Outfit">{String(new Date(p.ts).getHours()).padStart(2, "0")} h</text>)}
              <path d={linea("tabla")} fill="none" stroke="#c9ced8" strokeWidth="3" strokeDasharray="9 9" opacity=".7" />
              <path className="tv-draw" d={linea("medida")} fill="none" stroke="#7eb3ff" strokeWidth="6" strokeLinejoin="round" />
              {ultimo && <>
                <line x1={x(ultimo.ts)} x2={x(ultimo.ts)} y1={PADT - 8} y2={H - PADB} stroke="#7eb3ff" strokeWidth="2" strokeDasharray="4 6" opacity=".6" />
                <text x={x(ultimo.ts)} y={PADT - 16} textAnchor="middle" fontSize="26" letterSpacing="3" fill="#7eb3ff" fontFamily="Outfit">AHORA</text>
                <circle cx={x(ultimo.ts)} cy={y(ultimo.medida)} r="11" fill="#eef1f6" />
              </>}
            </svg>
          ) : <div style={{ flex: 1, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 32, color: GRIS }}>Sin datos del mareógrafo</div>}
        </section>

        <aside style={{ display: "flex", flexDirection: "column", gap: 22, minHeight: 0 }}>
          <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 4, animationDelay: ".3s" }}>
            <div style={{ fontSize: 22, letterSpacing: ".3em", color: T3, fontWeight: 500 }}>AHORA</div>
            <div style={{ display: "flex", alignItems: "center", gap: 22 }}>
              <div className="tvk-num" style={{ fontSize: 160, lineHeight: 1, fontWeight: 200 }}>{metros(actual?.altura)}<span style={{ fontSize: 56, color: GRIS }}> m</span></div>
              {rio?.tendencia && <div style={{ display: "flex", flexDirection: "column", alignItems: "center", color: baja ? "#a78bfa" : "#67e8f9", fontSize: 30, fontWeight: 600 }}>
                <Flecha baja={baja} tam={56} />
                {baja ? "BAJA" : "SUBE"}
              </div>}
            </div>
            {actual && <div style={{ fontSize: 30, color: CLARO }}>{Math.abs(Math.round((actual.altura - actual.tabla) * 100))} cm {actual.altura >= actual.tabla ? "sobre" : "bajo"} la tabla</div>}
          </div>
          {pleaPron && (
            <div className="tv-up tvk-num" style={{ display: "flex", alignItems: "center", gap: 16, padding: "18px 22px", borderRadius: 3, background: "rgba(255,255,255,0.04)", border: `1px solid ${LINEA}`, animationDelay: ".45s" }}>
              <Olas tam={44} />
              <div>
                <div style={{ fontSize: 22, color: T3, letterSpacing: ".3em" }}>PRÓXIMA PLEAMAR</div>
                <div style={{ fontSize: 52, fontWeight: 400 }}>{pleaPron.hora} <span style={{ color: "#67e8f9" }}>{metros(pleaPron.altura)} m</span></div>
              </div>
            </div>
          )}
          <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 6, animationDelay: ".6s" }}>
            {dias.map((d) => d.plea && (
              <div key={d.fecha} className="tvk-num" style={{ display: "flex", alignItems: "center", gap: 16, fontSize: 34 }}>
                <span style={{ width: 130, color: d.esHoy ? "#7eb3ff" : CLARO }}>{d.esHoy ? "Hoy" : `${d.corto} ${d.num}`}</span>
                <span style={{ color: GRIS }}>{d.plea.hora}</span>
                <span style={{ marginLeft: "auto", color: d.plea.altura >= PLEAMAR_ALTA ? "#67e8f9" : "#eef1f6", fontWeight: d.plea.altura >= PLEAMAR_ALTA ? 600 : 400 }}>{metros(d.plea.altura)} m</span>
              </div>
            ))}
          </div>
        </aside>
      </main>
      <Pie sigue={sigue} barra={barra} derecha="Hidrografía Naval · alerta Prefectura 3,00 m" />
    </div>
  );
}
