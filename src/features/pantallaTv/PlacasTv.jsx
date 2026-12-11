// Las tres placas de la TV de Oficina Técnica, a 1920×1080 (la pantalla las escala).
// La tele es de 32" y se mira desde lejos: nada importante va por debajo de ~40 px
// y lo chico (proveedor, fuentes) no baja de 22 px. En la tele todo sale al 71 %.
import { Cielo, Dibujo, FondoFeriadoFila, IconoClima } from "./FondosTv";
import { COLOR_FERIADO, fechaLarga, metros, PLEAMAR_ALTA } from "./logicaTv";

const GRIS = "#a3aab7", GRIS2 = "#7d8594", CLARO = "#c9ced8";
// Lo que se carga (el título del movimiento) va del mismo tamaño que la obra y casi blanco:
// en gris y más chico no se leía desde el fondo de la oficina.
const TITULO = "#dfe3ea";
const DEGRADE = { background: "linear-gradient(90deg,#7eb3ff,#67e8f9)", WebkitBackgroundClip: "text", backgroundClip: "text", color: "transparent" };
const CLIMA_NOMBRE = { lluvia: "Lluvia", tormenta: "Tormenta", nublado: "Nublado", sol: "Despejado" };

function Encabezado({ titulo, destaque, derecha1, derecha2, reloj }) {
  return (
    <header style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 40 }}>
      <h1 className="tv-up tvk-cortar" style={{ margin: 0, fontSize: 70, lineHeight: 1, fontWeight: 400, letterSpacing: ".1em", minWidth: 0 }}>
        {titulo} <span style={{ color: GRIS2 }}>·</span> <span style={DEGRADE}>{destaque}</span>
      </h1>
      <div className="tv-up" style={{ display: "flex", alignItems: "center", gap: 36, animationDelay: ".1s", flex: "none" }}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
          <div style={{ fontSize: 38, color: CLARO, whiteSpace: "nowrap" }}>{derecha1}</div>
          {derecha2}
        </div>
        <div className="tvk-num" style={{ fontSize: 110, lineHeight: 0.9, fontWeight: 300 }}>{reloj}</div>
      </div>
    </header>
  );
}

function Pie({ sigue, barra, derecha }) {
  return (
    <footer style={{ display: "flex", alignItems: "center", gap: 24, fontSize: 24, color: GRIS }}>
      <span style={{ letterSpacing: ".16em", whiteSpace: "nowrap", fontWeight: 500 }}>{sigue}</span>
      <div style={{ flex: 1, height: 4, background: "rgba(160,176,210,0.12)", borderRadius: 2, overflow: "hidden" }}>
        <div className="tv-bar" style={{ height: "100%", background: "linear-gradient(90deg,#1d4ed8,#67e8f9)", animationDuration: `${barra}s` }} />
      </div>
      {derecha && <span style={{ whiteSpace: "nowrap" }}>{derecha}</span>}
    </footer>
  );
}

const Alerta = ({ tam = 30, color = "#67e8f9" }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}><circle cx="12" cy="12" r="10" /><path d="M12 8v4" /><path d="M12 16h.01" /></svg>
);

const Aviso = ({ texto, tam = 28 }) => (
  <div style={{ display: "flex", gap: 12, alignItems: "flex-start", padding: "14px 18px", borderRadius: 4, background: "rgba(8,30,40,0.9)", border: "2px solid rgba(103,232,249,0.35)", fontSize: tam, lineHeight: 1.3 }}>
    <Alerta tam={tam + 4} />
    <span>{texto}</span>
  </div>
);

const Olas = ({ tam = 30 }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke="#67e8f9" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}><path d="M2 9c.6.5 1.2 1 2.5 1C7 10 7 8 9.5 8c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /><path d="M2 16c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /></svg>
);

const Flecha = ({ baja, tam = 40 }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" style={{ transform: baja ? "none" : "rotate(180deg)", flex: "none" }}><path d="M12 5v14" /><path d="m19 12-7 7-7-7" /></svg>
);

// ─────────────────────────── Próximos días: una fila por día ───────────────────────────
export function PlacaSemana({ dias, reloj, rango, sigue, barra }) {
  const total = dias.reduce((a, d) => a + d.movs.length, 0);
  return (
    <div style={{ width: 1920, height: 1080, padding: "38px 56px 28px", display: "flex", flexDirection: "column", gap: 22, background: "radial-gradient(1200px 700px at 100% 0%, rgba(59,100,246,0.09), transparent 60%), #08090d", overflow: "hidden" }}>
      <Encabezado titulo="LOGÍSTICA" destaque="PRÓXIMOS DÍAS" reloj={reloj} derecha1={rango}
        derecha2={<div style={{ fontSize: 28, color: GRIS }}>{total === 1 ? "1 movimiento" : `${total} movimientos`}</div>} />
      <main style={{ flex: 1, minHeight: 0, display: "flex", flexDirection: "column", gap: 12 }}>
        {dias.map((d, i) => <FilaDia key={d.fecha} d={d} i={i} />)}
      </main>
      <Pie sigue={sigue} barra={barra} derecha="Clima: Open-Meteo · Río: Hidrografía Naval" />
    </div>
  );
}

function FilaDia({ d, i }) {
  const n = d.movs.length;
  const fer = d.feriado;
  const colorFer = fer ? COLOR_FERIADO[fer.animacion] : null;
  const tag = fer ? "FERIADO" : d.esHoy ? "HOY" : d.largo;
  const tagColor = fer ? colorFer : d.esHoy ? "#7eb3ff" : GRIS;
  // Dos tarjetas anchas como mucho: con tres no entra ni el estado ni el título.
  // Si hay más, «+N más» y el día tiene su propia placa (MOVIMIENTOS_DIA_CARGADO).
  const visibles = n > 2 ? d.movs.slice(0, 2) : d.movs;
  const alta = d.plea && d.plea.altura >= PLEAMAR_ALTA;
  const borde = fer ? `${colorFer}88` : d.avisoCorto ? "rgba(103,232,249,0.45)" : d.esHoy ? "rgba(126,179,255,0.35)" : "rgba(160,176,210,0.14)";
  return (
    <section className="tv-slide" style={{ position: "relative", flex: n || fer ? "1.55 1 0" : "0.75 1 0", minHeight: 118, display: "grid", gridTemplateColumns: "300px minmax(0, 1fr) 360px", borderRadius: 6, background: d.esHoy ? "rgba(126,179,255,0.05)" : "rgba(160,176,210,0.035)", border: `2px solid ${borde}`, overflow: "hidden", animationDelay: `${0.15 + i * 0.08}s` }}>
      {fer ? <FondoFeriadoFila tipo={fer.animacion} w={1800} h={240} /> : d.clima ? <Cielo tipo={d.clima.tipo} intensidad={d.clima.lluvia} semilla={d.num} w={1800} h={240} /> : null}

      <div style={{ position: "relative", display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "0 26px", borderRight: "1px solid rgba(160,176,210,0.12)", minWidth: 0 }}>
        <div style={{ fontSize: 26, letterSpacing: ".18em", color: tagColor, fontWeight: 600 }}>{tag}</div>
        <div style={{ fontSize: 64, lineHeight: 1, fontWeight: 500, whiteSpace: "nowrap" }}>{d.corto} <span style={{ fontWeight: 300, color: CLARO }}>{d.num}</span></div>
        {fer && n > 0 && <div className="tvk-cortar" style={{ fontSize: 24, color: colorFer }}>{fer.nombre}</div>}
        {!fer && d.noLaborable && <div style={{ fontSize: 22, color: GRIS }}>No laborable</div>}
      </div>

      <div style={{ position: "relative", display: "flex", alignItems: "stretch", gap: 14, padding: "12px 14px", minWidth: 0 }}>
        {fer && !n && (
          <div className="tv-up" style={{ display: "flex", alignItems: "center", gap: 22, paddingLeft: 16, animationDelay: ".9s" }}>
            <span style={{ fontSize: 56, fontWeight: 400, textShadow: "0 2px 18px #08090d" }}>{fer.nombre}</span>
            <span style={{ fontSize: 30, color: CLARO, textShadow: "0 2px 12px #08090d" }}>No se trabaja</span>
          </div>
        )}
        {visibles.map((m, j) => <TarjetaFila key={m.id || j} m={m} solo={n === 1} delay={0.7 + i * 0.08 + j * 0.08} />)}
        {n > visibles.length && <div style={{ alignSelf: "center", display: "flex", flexDirection: "column", alignItems: "center", padding: "0 14px", whiteSpace: "nowrap" }}><span style={{ fontSize: 44, fontWeight: 600 }}>+{n - visibles.length}</span><span style={{ fontSize: 24, color: CLARO }}>{n - visibles.length === 1 ? "movimiento más" : "movimientos más"}</span></div>}
        {!n && !fer && <div style={{ alignSelf: "center", paddingLeft: 16, fontSize: 30, letterSpacing: ".12em", color: GRIS2 }}>SIN MOVIMIENTOS</div>}
      </div>

      <div className="tvk-num" style={{ position: "relative", display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "0 24px", background: "rgba(8,9,13,0.6)", borderLeft: "1px solid rgba(160,176,210,0.12)", whiteSpace: "nowrap" }}>
        {d.clima ? (
          <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
            <IconoClima tipo={d.clima.tipo} tam={44} />
            <span style={{ fontSize: 44, lineHeight: 1, fontWeight: 400 }}>{d.clima.max}°</span>
            <span style={{ fontSize: 34, color: d.clima.lluvia >= 60 ? "#67e8f9" : CLARO }}>{d.clima.lluvia} %</span>
          </div>
        ) : <div style={{ fontSize: 26, color: GRIS2 }}>Sin pronóstico</div>}
        {d.plea && (
          <div style={{ display: "flex", alignItems: "center", gap: 12, fontSize: 30, color: CLARO }}>
            <Olas tam={34} />
            <span>{d.plea.hora}</span>
            <span style={{ color: alta ? "#67e8f9" : "#eef1f6", fontWeight: alta ? 600 : 400 }}>{metros(d.plea.altura)} m</span>
          </div>
        )}
        {d.avisoCorto && (
          <div style={{ display: "flex", alignItems: "center", gap: 10, fontSize: 26, color: "#67e8f9", fontWeight: 500 }}>
            <Alerta tam={28} /> {d.avisoCorto}
          </div>
        )}
      </div>
    </section>
  );
}

function TarjetaFila({ m, solo, delay }) {
  return (
    <div className="tv-up" style={{ flex: "1 1 0", minWidth: 0, maxWidth: solo ? 1000 : 640, display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "6px 18px 6px 16px", borderRadius: 5, background: "rgba(15,17,23,0.92)", border: "1px solid rgba(160,176,210,0.18)", borderLeft: `7px solid ${m.estadoColor}`, animationDelay: `${delay}s`, opacity: m.realizado ? 0.5 : 1, overflow: "hidden" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
        <span className="tvk-num" style={{ fontSize: 48, lineHeight: 1, fontWeight: 400 }}>{m.hora}</span>
        <Dibujo tipo={m.dibujo} ancho={88} />
        <span style={{ marginLeft: "auto", fontSize: 24, fontWeight: 600, color: m.estadoColor, whiteSpace: "nowrap" }}>{m.estado}</span>
      </div>
      <div className="tvk-cortar" style={{ fontSize: 40, lineHeight: 1.1, fontWeight: 600 }}>
        {m.obra || m.titulo}{m.obra && <span style={{ fontWeight: 400, color: TITULO }}> {m.titulo}</span>}
      </div>
      <div className="tvk-cortar" style={{ fontSize: 26, color: m.union ? "#a78bfa" : m.color }}>{m.union || m.recursos}{solo && !m.union && m.ruta && <span style={{ color: CLARO }}> · {m.ruta}</span>}</div>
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
  // Corto: «MIÉRCOLES 16» no entra al lado del reloj; la fecha completa va a la derecha.
  const titulo = d.esHoy ? "HOY" : `${d.corto.toUpperCase()} ${d.num}`;
  const fmtFalta = (x) => (x >= 60 ? `en ${Math.floor(x / 60)} h ${String(x % 60).padStart(2, "0")}` : `en ${x} min`);
  return (
    <div style={{ width: 1920, height: 1080, padding: "38px 56px 28px", display: "flex", flexDirection: "column", gap: 22, background: "radial-gradient(1200px 700px at 0% 0%, rgba(59,100,246,0.10), transparent 60%), #08090d", overflow: "hidden", position: "relative" }}>
      <Encabezado titulo="LOGÍSTICA" destaque={titulo} reloj={reloj} derecha1={fechaLarga(d.fecha)}
        derecha2={<div style={{ fontSize: 28, color: GRIS }}>{movs.length === 1 ? "1 movimiento" : `${movs.length} movimientos`}</div>} />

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
              <article key={m.id || i} className="tv-up" style={{ flex: compacto ? "1 1 0" : "none", minHeight: 0, display: "grid", gridTemplateColumns: compacto ? "150px 100px minmax(0, 1fr) auto" : "190px 140px minmax(0, 1fr) auto", gap: 22, alignItems: "center", padding: compacto ? "6px 24px 6px 20px" : "20px 28px 20px 24px", borderRadius: 5, background: resaltar ? "rgba(126,179,255,0.08)" : "rgba(160,176,210,0.045)", border: `2px solid ${resaltar ? "rgba(126,179,255,0.4)" : "rgba(160,176,210,0.12)"}`, borderLeft: `8px solid ${m.estadoColor}`, animationDelay: `${0.45 + i * 0.1}s`, opacity: pasado ? 0.45 : 1, overflow: "hidden" }}>
                <div className="tvk-num" style={{ fontSize: compacto ? 56 : 72, lineHeight: 1, fontWeight: 400 }}>{m.hora}</div>
                <Dibujo tipo={m.dibujo} ancho={compacto ? 100 : 140} />
                <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 42 : 50, fontWeight: 600, lineHeight: 1.1 }}>{m.obra || m.titulo}{m.obra && <span style={{ color: TITULO, fontWeight: 400 }}> {m.titulo}</span>}</div>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 26 : 30, color: CLARO }}><span style={{ color: m.color }}>{m.recursos}</span>{m.ruta && <span> · {m.ruta}</span>}</div>
                </div>
                <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
                  <span style={{ fontSize: 28, fontWeight: 600, color: m.estadoColor, whiteSpace: "nowrap" }}>{m.estado}</span>
                  {(marca || m.union) && <span style={{ fontSize: 26, color: marca ? "#7eb3ff" : "#a78bfa", whiteSpace: "nowrap" }}>{marca || m.union}</span>}
                </div>
              </article>
            );
          })}
          {movs.length > visibles.length && <div style={{ fontSize: 32, color: CLARO, padding: "2px 6px" }}>+{movs.length - visibles.length} movimientos más</div>}
        </div>

        <aside style={{ display: "flex", flexDirection: "column", gap: 20, minHeight: 0 }}>
          <div className="tv-up" style={{ position: "relative", overflow: "hidden", display: "flex", alignItems: "center", gap: 22, padding: "22px 26px", borderRadius: 5, background: "rgba(160,176,210,0.045)", border: "2px solid rgba(160,176,210,0.12)", animationDelay: ".35s" }}>
            {d.clima && <Cielo tipo={d.clima.tipo} intensidad={Math.max(60, d.clima.lluvia)} semilla={9} w={560} h={170} />}
            {d.clima ? <>
              <div style={{ position: "relative" }}><IconoClima tipo={d.clima.tipo} tam={76} /></div>
              <div className="tvk-num" style={{ position: "relative", display: "flex", flexDirection: "column", gap: 4, whiteSpace: "nowrap" }}>
                <div style={{ fontSize: 46, fontWeight: 400 }}>{d.clima.max}° <span style={{ color: GRIS, fontWeight: 300 }}>/ {d.clima.min}°</span></div>
                <div style={{ fontSize: 30, color: CLARO }}>{CLIMA_NOMBRE[d.clima.tipo]} · {d.clima.lluvia} % de lluvia</div>
                <div style={{ fontSize: 30, color: d.clima.viento >= 35 ? "#67e8f9" : CLARO }}>Viento {Math.round(d.clima.viento)} km/h</div>
              </div>
            </> : <div style={{ fontSize: 30, color: GRIS }}>Sin pronóstico del clima</div>}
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
    <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 12, padding: "22px 26px", borderRadius: 5, background: "rgba(160,176,210,0.045)", border: "2px solid rgba(160,176,210,0.12)", animationDelay: ".65s" }}>
      <div style={{ fontSize: 26, letterSpacing: ".14em", color: GRIS, fontWeight: 500 }}>{actual ? "RÍO AHORA" : "PLEAMAR"}</div>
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
    <div style={{ width: 1920, height: 1080, padding: "38px 56px 28px", display: "flex", flexDirection: "column", gap: 24, background: "radial-gradient(1400px 800px at 50% 110%, rgba(59,100,246,0.10), transparent 60%), #08090d", overflow: "hidden" }}>
      <Encabezado titulo="EL RÍO" destaque="SAN FERNANDO" reloj={reloj} derecha1={fechaLarga(hoy)} derecha2={null} />
      {aviso && <div className="tv-up" style={{ animationDelay: ".3s" }}><Aviso texto={aviso} tam={34} /></div>}
      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "minmax(0, 1.75fr) minmax(0, 1fr)", gap: 40 }}>
        <section className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, padding: "20px 24px 12px", borderRadius: 5, background: "rgba(160,176,210,0.045)", border: "2px solid rgba(160,176,210,0.12)", animationDelay: ".2s", minHeight: 0 }}>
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
            <div style={{ fontSize: 28, letterSpacing: ".14em", color: GRIS, fontWeight: 500 }}>AHORA</div>
            <div style={{ display: "flex", alignItems: "center", gap: 22 }}>
              <div className="tvk-num" style={{ fontSize: 160, lineHeight: 1, fontWeight: 300 }}>{metros(actual?.altura)}<span style={{ fontSize: 56, color: GRIS }}> m</span></div>
              {rio?.tendencia && <div style={{ display: "flex", flexDirection: "column", alignItems: "center", color: baja ? "#a78bfa" : "#67e8f9", fontSize: 30, fontWeight: 600 }}>
                <Flecha baja={baja} tam={56} />
                {baja ? "BAJA" : "SUBE"}
              </div>}
            </div>
            {actual && <div style={{ fontSize: 30, color: CLARO }}>{Math.abs(Math.round((actual.altura - actual.tabla) * 100))} cm {actual.altura >= actual.tabla ? "sobre" : "bajo"} la tabla</div>}
          </div>
          {pleaPron && (
            <div className="tv-up tvk-num" style={{ display: "flex", alignItems: "center", gap: 16, padding: "18px 22px", borderRadius: 5, background: "rgba(103,232,249,0.06)", border: "2px solid rgba(103,232,249,0.3)", animationDelay: ".45s" }}>
              <Olas tam={44} />
              <div>
                <div style={{ fontSize: 26, color: GRIS, letterSpacing: ".1em" }}>PRÓXIMA PLEAMAR</div>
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
