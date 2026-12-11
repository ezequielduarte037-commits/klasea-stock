// Las tres placas de la TV de Oficina Técnica, a 1920×1080 (la pantalla las escala).
import { Cielo, Dibujo, FondoFeriado, IconoClima } from "./FondosTv";
import { COLOR_FERIADO, fechaLarga, metros, PLEAMAR_ALTA } from "./logicaTv";

const GRIS = "#969eac", GRIS2 = "#737a89", CLARO = "#c0c6d0";
const DEGRADE = { background: "linear-gradient(90deg,#7eb3ff,#67e8f9)", WebkitBackgroundClip: "text", backgroundClip: "text", color: "transparent" };
const CLIMA_NOMBRE = { lluvia: "Lluvia", tormenta: "Tormenta", nublado: "Nublado", sol: "Despejado" };

function Encabezado({ titulo, destaque, derecha1, derecha2, reloj, tam = 72 }) {
  return (
    <header style={{ display: "flex", alignItems: "flex-end", justifyContent: "space-between", gap: 40 }}>
      <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, minWidth: 0 }}>
        <div style={{ fontSize: 18, letterSpacing: ".3em", color: GRIS, fontWeight: 500 }}>KLASE A · OFICINA TÉCNICA</div>
        <h1 className="tvk-cortar" style={{ margin: 0, fontSize: tam, lineHeight: 1, fontWeight: 300, letterSpacing: ".14em" }}>{titulo} <span style={{ color: GRIS2 }}>·</span> <span style={DEGRADE}>{destaque}</span></h1>
      </div>
      <div className="tv-up" style={{ display: "flex", alignItems: "flex-end", gap: 36, animationDelay: ".1s", flex: "none" }}>
        <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
          <div style={{ fontSize: 30, color: CLARO }}>{derecha1}</div>
          {derecha2}
        </div>
        <div className="tvk-num" style={{ fontSize: 92, lineHeight: 0.9, fontWeight: 300 }}>{reloj}</div>
      </div>
    </header>
  );
}

function Pie({ sigue, barra, derecha }) {
  return (
    <footer style={{ display: "flex", alignItems: "center", gap: 24, fontSize: 19, color: GRIS }}>
      <span style={{ letterSpacing: ".2em", whiteSpace: "nowrap" }}>{sigue}</span>
      <div style={{ flex: 1, height: 3, background: "rgba(160,176,210,0.12)", borderRadius: 2, overflow: "hidden" }}>
        <div className="tv-bar" style={{ height: "100%", background: "linear-gradient(90deg,#1d4ed8,#67e8f9)", animationDuration: `${barra}s` }} />
      </div>
      <span style={{ whiteSpace: "nowrap" }}>{derecha}</span>
    </footer>
  );
}

const Aviso = ({ texto, tam = 18 }) => (
  <div style={{ display: "flex", gap: 8, alignItems: "flex-start", padding: "10px 12px", borderRadius: 3, background: "rgba(8,30,40,0.88)", border: "1px solid rgba(103,232,249,0.28)", fontSize: tam, lineHeight: 1.35 }}>
    <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#67e8f9" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none", marginTop: 2 }}><circle cx="12" cy="12" r="10" /><path d="M12 8v4" /><path d="M12 16h.01" /></svg>
    <span>{texto}</span>
  </div>
);

const Olas = ({ tam = 22 }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke="#67e8f9" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none" }}><path d="M2 9c.6.5 1.2 1 2.5 1C7 10 7 8 9.5 8c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /><path d="M2 16c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1" /></svg>
);

// ─────────────────────────── 5 días ───────────────────────────
export function PlacaSemana({ dias, reloj, rango, sigue, barra }) {
  const total = dias.reduce((a, d) => a + d.movs.length, 0);
  return (
    <div style={{ width: 1920, height: 1080, padding: "52px 72px 40px", display: "flex", flexDirection: "column", gap: 28, background: "radial-gradient(1200px 700px at 100% 0%, rgba(59,100,246,0.09), transparent 60%), #08090d", overflow: "hidden" }}>
      <Encabezado titulo="LOGÍSTICA" destaque="5 DÍAS" tam={68} reloj={reloj} derecha1={rango}
        derecha2={<div style={{ fontSize: 20, color: GRIS }}>Días hábiles · {total === 1 ? "1 movimiento" : `${total} movimientos`}</div>} />
      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "repeat(5, minmax(0, 1fr))", gap: 20 }}>
        {dias.map((d, i) => <ColumnaDia key={d.fecha} d={d} i={i} />)}
      </main>
      <Pie sigue={sigue} barra={barra} derecha="Clima: Open-Meteo · Pleamar: Servicio de Hidrografía Naval, San Fernando" />
    </div>
  );
}

function ColumnaDia({ d, i }) {
  const n = d.movs.length;
  const fer = d.feriado;
  const colorFer = fer ? COLOR_FERIADO[fer.animacion] : null;
  const tag = fer ? "FERIADO" : d.esHoy ? "HOY" : d.largo;
  const tagColor = fer ? colorFer : d.esHoy ? "#7eb3ff" : GRIS;
  const max = 5;
  const visibles = n > max ? d.movs.slice(0, max - 1) : d.movs;
  const unoSolo = n === 1;
  const alta = d.plea && d.plea.altura >= PLEAMAR_ALTA;
  return (
    <section className="tv-slide" style={{ position: "relative", display: "flex", flexDirection: "column", minHeight: 0, borderRadius: 4, background: "rgba(160,176,210,0.03)", border: `1px solid ${fer ? `${colorFer}66` : d.aviso ? "rgba(103,232,249,0.30)" : "rgba(160,176,210,0.12)"}`, animationDelay: `${0.2 + i * 0.09}s`, overflow: "hidden" }}>
      {fer ? <FondoFeriado tipo={fer.animacion} /> : d.clima ? <Cielo tipo={d.clima.tipo} intensidad={d.clima.lluvia} semilla={d.num} /> : null}
      <div style={{ position: "relative", display: "flex", alignItems: "flex-end", justifyContent: "space-between", gap: 10, padding: "20px 22px 14px" }}>
        <div style={{ display: "flex", flexDirection: "column", gap: 2 }}>
          <div style={{ fontSize: 17, letterSpacing: ".24em", color: tagColor, fontWeight: 600 }}>{tag}</div>
          <div style={{ fontSize: 30, fontWeight: 500 }}>{d.corto} <span style={{ fontWeight: 300, color: CLARO }}>{d.num}</span></div>
        </div>
        {n > 0 && <div style={{ fontSize: 19, color: n >= 5 ? "#67e8f9" : GRIS, fontWeight: 500, whiteSpace: "nowrap" }}>{n === 1 ? "1 movimiento" : `${n} movimientos`}</div>}
      </div>
      <div className="tvk-num" style={{ position: "relative", display: "flex", alignItems: "center", gap: 10, padding: "10px 20px", background: alta ? "rgba(8,40,52,0.9)" : "rgba(8,9,13,0.55)", borderTop: "1px solid rgba(160,176,210,0.10)", borderBottom: "1px solid rgba(160,176,210,0.10)", fontSize: 20, color: CLARO, whiteSpace: "nowrap" }}>
        {d.clima ? <>
          <IconoClima tipo={d.clima.tipo} tam={30} />
          <span style={{ color: "#eef1f6" }}>{d.clima.max}°</span>
          <span style={{ color: d.clima.lluvia >= 60 ? "#67e8f9" : CLARO }}>{d.clima.lluvia} %</span>
        </> : <span style={{ color: GRIS2 }}>Sin pronóstico</span>}
        {d.plea && <>
          <span style={{ marginLeft: "auto" }}><Olas /></span>
          <span>{d.plea.hora} · <span style={{ color: alta ? "#67e8f9" : "#eef1f6", fontWeight: alta ? 600 : 400 }}>{metros(d.plea.altura)} m</span></span>
        </>}
      </div>
      <div style={{ position: "relative", flex: 1, minHeight: 0, display: "flex", flexDirection: "column", gap: 10, padding: "14px 14px 16px" }}>
        {fer && (
          <div className="tv-up" style={{ flex: n ? "none" : 1, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 10, textAlign: "center", padding: n ? "6px 0 10px" : 0, animationDelay: "1.1s" }}>
            {!n && <div style={{ fontSize: 18, letterSpacing: ".32em", color: colorFer, fontWeight: 600 }}>FERIADO</div>}
            <div style={{ fontSize: n ? 24 : 36, lineHeight: 1.15, padding: "0 10px", textShadow: "0 2px 18px #08090d" }}>{fer.nombre}</div>
            {!n && <div style={{ fontSize: 19, color: CLARO, textShadow: "0 2px 12px #08090d" }}>No se trabaja</div>}
          </div>
        )}
        {!fer && d.noLaborable && <div style={{ fontSize: 16, letterSpacing: ".14em", color: GRIS, padding: "0 4px" }}>NO LABORABLE</div>}
        {unoSolo ? <TarjetaGrande m={d.movs[0]} delay={1 + i * 0.1} /> : visibles.map((m, j) => <TarjetaChica key={m.id || j} m={m} delay={1 + i * 0.1 + j * 0.08} />)}
        {n > visibles.length && !unoSolo && <div style={{ fontSize: 19, color: GRIS, padding: "2px 4px" }}>+{n - visibles.length} movimientos más</div>}
        {!n && !fer && <div style={{ flex: 1, display: "flex", alignItems: "center", justifyContent: "center", border: "1px dashed rgba(160,176,210,0.18)", borderRadius: 3, fontSize: 18, letterSpacing: ".14em", color: GRIS }}>SIN MOVIMIENTOS</div>}
        {d.aviso && <div style={{ marginTop: "auto" }}><Aviso texto={d.aviso} /></div>}
      </div>
    </section>
  );
}

function TarjetaChica({ m, delay }) {
  return (
    <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 4, padding: "11px 14px", borderRadius: 3, background: "rgba(15,17,23,0.86)", border: "1px solid rgba(160,176,210,0.16)", animationDelay: `${delay}s`, opacity: m.realizado ? 0.5 : 1 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
        <span className="tvk-num" style={{ fontSize: 26, fontWeight: 300 }}>{m.hora}</span>
        <Dibujo tipo={m.dibujo} ancho={56} />
        <span style={{ marginLeft: "auto", fontSize: 17, fontWeight: 600, color: m.estadoColor }}>{m.estado}</span>
      </div>
      <div className="tvk-cortar" style={{ fontSize: 22, fontWeight: 500, lineHeight: 1.2 }}>{m.titulo}{m.obra && <span style={{ color: GRIS, fontWeight: 400 }}> · {m.obra}</span>}</div>
      <div className="tvk-cortar" style={{ fontSize: 18, color: m.color }}>{m.union || m.recursos}</div>
    </div>
  );
}

function TarjetaGrande({ m, delay }) {
  return (
    <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, padding: "16px 18px", borderRadius: 3, background: "rgba(15,17,23,0.86)", border: "1px solid rgba(160,176,210,0.18)", animationDelay: `${delay}s` }}>
      <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
        <span className="tvk-num" style={{ fontSize: 42, lineHeight: 1, fontWeight: 300 }}>{m.hora}</span>
        <span style={{ marginLeft: "auto", padding: "4px 10px", borderRadius: 3, border: `1px solid ${m.estadoColor}55`, color: m.estadoColor, fontWeight: 600, fontSize: 17 }}>{m.estado}</span>
      </div>
      <div style={{ display: "flex", gap: 14, alignItems: "flex-end" }}>{m.vehiculos.slice(0, 2).map((v, k) => <Dibujo key={k} tipo={v} ancho={104} />)}</div>
      <div style={{ fontSize: 26, fontWeight: 500, lineHeight: 1.2 }}>{m.titulo}{m.obra && <span style={{ color: GRIS, fontWeight: 400 }}> · {m.obra}</span>}</div>
      <div style={{ fontSize: 20, color: m.color, lineHeight: 1.35 }}>{m.recursos}</div>
      {m.ruta && <div style={{ fontSize: 20, color: CLARO }}>{m.ruta}</div>}
      {m.union && <div style={{ fontSize: 18, color: "#a78bfa" }}>{m.union}</div>}
    </div>
  );
}

// ─────────────────────────── Un día ───────────────────────────
const pctHora = (min) => Math.max(0, Math.min(100, (min - 420) / 720 * 100));

export function PlacaDia({ d, reloj, ahoraMin, sigue, barra, rio }) {
  const movs = d.movs;
  const compacto = movs.length > 3;
  const maxFilas = 7;
  const visibles = movs.length > maxFilas ? movs.slice(0, maxFilas - 1) : movs;
  const proximo = d.esHoy ? movs.find((m) => m.min != null && m.min > ahoraMin) : null;
  const horas = Array.from({ length: 13 }, (_, i) => ({ pct: i / 12 * 100, txt: String(7 + i).padStart(2, "0") }));
  const conHora = movs.filter((m) => m.min != null);
  const titulo = d.esHoy ? "HOY" : `${d.largo} ${d.num}`;
  const climaTitulo = d.esHoy ? "CLIMA DE HOY" : `CLIMA DEL ${d.largo}`;
  const fmtFalta = (x) => (x >= 60 ? `en ${Math.floor(x / 60)} h ${String(x % 60).padStart(2, "0")} min` : `en ${x} min`);
  return (
    <div style={{ width: 1920, height: 1080, padding: "52px 72px 40px", display: "flex", flexDirection: "column", gap: 28, background: "radial-gradient(1200px 700px at 0% 0%, rgba(59,100,246,0.10), transparent 60%), #08090d", overflow: "hidden", position: "relative" }}>
      <Encabezado titulo="LOGÍSTICA" destaque={titulo} reloj={reloj} derecha1={fechaLarga(d.fecha)}
        derecha2={<div style={{ fontSize: 20, color: GRIS }}>{`${d.esHoy ? "Hoy" : "Día cargado"} · ${movs.length === 1 ? "1 movimiento" : `${movs.length} movimientos`}`}</div>} />

      <section className="tv-fade" style={{ position: "relative", height: 74, animationDelay: ".2s" }}>
        <div style={{ position: "absolute", left: 0, right: 0, top: 30, height: 2, background: "rgba(160,176,210,0.16)" }} />
        {d.esHoy && <div className="tv-fill" style={{ position: "absolute", left: 0, top: 30, height: 2, width: `${pctHora(ahoraMin)}%`, background: "linear-gradient(90deg,#1d4ed8,#7eb3ff)", animationDelay: ".3s" }} />}
        {horas.map((h) => (
          <div key={h.txt}>
            <div className="tvk-num" style={{ position: "absolute", left: `${h.pct}%`, top: 44, transform: "translateX(-50%)", fontSize: 19, color: GRIS2 }}>{h.txt}</div>
            <div style={{ position: "absolute", left: `${h.pct}%`, top: 26, width: 1, height: 10, background: "rgba(160,176,210,0.25)" }} />
          </div>
        ))}
        {conHora.map((m, i) => (
          <div key={m.id || i} className="tv-up" style={{ position: "absolute", left: `${pctHora(m.min)}%`, top: i > 0 && conHora[i - 1].min === m.min ? 4 : 22, width: 18, height: 18, marginLeft: -9, borderRadius: "50%", background: m.color, boxShadow: "0 0 0 4px #08090d", animationDelay: `${0.6 + i * 0.12}s` }} />
        ))}
        {d.esHoy && (
          <div style={{ position: "absolute", left: `${pctHora(ahoraMin)}%`, top: 0, width: 0, height: 74 }}>
            <div className="tv-now" style={{ position: "absolute", left: -60, top: 8, width: 120, display: "flex", flexDirection: "column", alignItems: "center" }}>
              <div className="tv-ring" style={{ position: "absolute", left: "50%", top: 14, width: 18, height: 18, marginLeft: -11, borderRadius: "50%", border: "2px solid #7eb3ff" }} />
              <div style={{ fontSize: 15, letterSpacing: ".24em", color: "#7eb3ff", fontWeight: 600, marginTop: -6 }}>AHORA</div>
              <div style={{ width: 14, height: 14, marginTop: 4, borderRadius: "50%", background: "#eef1f6", boxShadow: "0 0 0 5px rgba(126,179,255,0.35)" }} />
            </div>
          </div>
        )}
      </section>

      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "minmax(0, 2.4fr) minmax(0, 1fr)", gap: 48 }}>
        <div style={{ display: "flex", flexDirection: "column", gap: compacto ? 10 : 18, minHeight: 0 }}>
          {visibles.map((m, i) => {
            const d2 = d.esHoy && m.min != null ? m.min - ahoraMin : null;
            const enCurso = d2 != null && d2 <= 0 && d2 > -180;
            const esProx = proximo && m.id === proximo.id;
            const marca = enCurso ? "En curso" : esProx ? `Próximo · ${fmtFalta(d2)}` : "";
            const resaltar = enCurso || esProx;
            const pasado = (d2 != null && d2 <= -180) || m.realizado;
            return (
              <article key={m.id || i} className="tv-up" style={{ display: "grid", gridTemplateColumns: compacto ? "108px 72px minmax(0, 1fr) 260px" : "150px 120px minmax(0, 1fr) 270px", gap: compacto ? 18 : 26, alignItems: "center", padding: compacto ? "13px 24px 13px 22px" : "24px 30px 24px 26px", borderRadius: 4, background: resaltar ? "rgba(126,179,255,0.07)" : "rgba(160,176,210,0.045)", border: `1px solid ${resaltar ? "rgba(126,179,255,0.32)" : "rgba(160,176,210,0.12)"}`, animationDelay: `${0.45 + i * (compacto ? 0.09 : 0.15)}s`, opacity: pasado ? 0.45 : 1 }}>
                <div className="tvk-num" style={{ fontSize: compacto ? 40 : 56, lineHeight: 1, fontWeight: 300 }}>{m.hora}</div>
                <Dibujo tipo={m.dibujo} ancho={compacto ? 72 : 116} />
                <div style={{ display: "flex", flexDirection: "column", gap: 4, minWidth: 0 }}>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 27 : 34, fontWeight: 500, lineHeight: 1.2 }}>{m.titulo}{m.obra && <span style={{ color: GRIS, fontWeight: 300 }}> · {m.obra}</span>}</div>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 21 : 24, color: CLARO }}><span style={{ color: m.color }}>{m.recursos}</span>{m.ruta && <span> · {m.ruta}</span>}</div>
                </div>
                <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
                  <span style={{ padding: "4px 12px", borderRadius: 3, border: `1px solid ${m.estadoColor}55`, color: m.estadoColor, fontWeight: 600, fontSize: 18 }}>{m.estado}</span>
                  {(marca || m.union) && <span className="tvk-cortar" style={{ fontSize: 18, color: marca ? "#7eb3ff" : "#a78bfa", maxWidth: 260 }}>{marca || m.union}</span>}
                </div>
              </article>
            );
          })}
          {movs.length > visibles.length && <div style={{ fontSize: 21, color: GRIS, padding: "2px 6px" }}>+{movs.length - visibles.length} movimientos más</div>}
        </div>

        <aside style={{ display: "flex", flexDirection: "column", gap: 22, minHeight: 0 }}>
          <div className="tv-up" style={{ position: "relative", overflow: "hidden", display: "flex", alignItems: "center", gap: 20, padding: "22px 24px", borderRadius: 4, background: "rgba(160,176,210,0.045)", border: "1px solid rgba(160,176,210,0.12)", animationDelay: ".35s" }}>
            {d.clima && <Cielo tipo={d.clima.tipo} intensidad={Math.max(60, d.clima.lluvia)} semilla={9} w={520} h={150} />}
            {d.clima ? <>
              <div style={{ position: "relative" }}><IconoClima tipo={d.clima.tipo} tam={64} /></div>
              <div style={{ position: "relative", display: "flex", flexDirection: "column", gap: 4 }}>
                <div style={{ fontSize: 17, letterSpacing: ".22em", color: GRIS }}>{climaTitulo}</div>
                <div className="tvk-num" style={{ fontSize: 36, fontWeight: 300, whiteSpace: "nowrap" }}>{CLIMA_NOMBRE[d.clima.tipo]} {d.clima.max}° <span style={{ color: GRIS2 }}>/ {d.clima.min}°</span></div>
                <div style={{ fontSize: 21, color: CLARO }}>Lluvia {d.clima.lluvia} % · viento {Math.round(d.clima.viento)} km/h</div>
              </div>
            </> : <div style={{ fontSize: 21, color: GRIS }}>Sin pronóstico del clima</div>}
          </div>
          {d.aviso && <div className="tv-up" style={{ animationDelay: ".5s" }}><Aviso texto={d.aviso} tam={22} /></div>}
          <TarjetaRio d={d} rio={rio} />
        </aside>
      </main>
      <Pie sigue={sigue} barra={barra} derecha={`Se actualiza sola · ${reloj}`} />
    </div>
  );
}

function TarjetaRio({ d, rio }) {
  const actual = d.esHoy ? rio?.actual : null;
  const baja = rio?.tendencia?.direccion === "baja";
  return (
    <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 14, padding: "22px 24px", borderRadius: 4, background: "rgba(160,176,210,0.045)", border: "1px solid rgba(160,176,210,0.12)", animationDelay: ".65s" }}>
      <div style={{ fontSize: 17, letterSpacing: ".22em", color: GRIS }}>{actual ? "RÍO AHORA · SAN FERNANDO" : `PLEAMAR ${d.esHoy ? "DE HOY" : `DEL ${d.largo}`} · SAN FERNANDO`}</div>
      {actual ? (
        <div style={{ display: "flex", alignItems: "center", gap: 20 }}>
          <div className="tvk-num" style={{ fontSize: 84, lineHeight: 1, fontWeight: 300 }}>{metros(actual.altura)}<span style={{ fontSize: 36, color: GRIS }}> m</span></div>
          {rio?.tendencia && <div style={{ display: "flex", alignItems: "center", gap: 8, fontSize: 21, color: baja ? "#a78bfa" : "#67e8f9", fontWeight: 500 }}>
            <svg width="36" height="36" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" style={{ transform: baja ? "none" : "rotate(180deg)" }}><path d="M12 5v14" /><path d="m19 12-7 7-7-7" /></svg>
            {baja ? "Bajando" : "Subiendo"} {Math.round((rio.tendencia.tasa || 0) * 100)} cm/h
          </div>}
        </div>
      ) : d.plea ? (
        <div style={{ display: "flex", alignItems: "baseline", gap: 16 }}>
          <div className="tvk-num" style={{ fontSize: 84, lineHeight: 1, fontWeight: 300 }}>{metros(d.plea.altura)}<span style={{ fontSize: 36, color: GRIS }}> m</span></div>
          <div style={{ fontSize: 22, color: "#67e8f9" }}>a las {d.plea.hora}</div>
        </div>
      ) : <div style={{ fontSize: 21, color: GRIS }}>Sin datos del SHN</div>}
      {actual && d.plea && (
        <div className="tvk-num" style={{ display: "flex", alignItems: "center", gap: 12, paddingTop: 12, borderTop: "1px solid rgba(160,176,210,0.12)", fontSize: 22 }}>
          <span style={{ color: GRIS }}>Pleamar</span> {d.plea.hora} <span style={{ color: GRIS2 }}>·</span> <span style={{ color: "#67e8f9" }}>{metros(d.plea.altura)} m</span>
        </div>
      )}
      <div style={{ fontSize: 18, color: GRIS }}>{rio?.avisos?.length ? "SHN · hay avisos vigentes" : "SHN · sin avisos de crecida"}</div>
    </div>
  );
}

// ─────────────────────────── El río ───────────────────────────
export function PlacaRio({ rio, dias, reloj, hoy, sigue, barra }) {
  const serie = (rio?.serie || []).map((p) => ({ ...p, ts: new Date(p.t).getTime() })).filter((p) => !Number.isNaN(p.ts));
  const W = 1040, H = 560, PADL = 70, PADB = 46, PADT = 40;
  const t0 = serie[0]?.ts ?? 0, t1 = serie[serie.length - 1]?.ts ?? 1;
  const vmax = Math.max(2, ...serie.flatMap((p) => [p.medida ?? 0, p.tabla ?? 0])) + 0.2;
  const x = (ts) => PADL + (ts - t0) / Math.max(1, t1 - t0) * (W - PADL - 10);
  const y = (v) => PADT + (1 - v / vmax) * (H - PADT - PADB);
  const linea = (k) => serie.filter((p) => p[k] != null).map((p, i) => `${i ? "L" : "M"}${x(p.ts).toFixed(1)} ${y(p[k]).toFixed(1)}`).join(" ");
  const medidos = serie.filter((p) => p.medida != null);
  const ultimo = medidos[medidos.length - 1];
  const marcas = [];
  for (let v = 0; v <= vmax; v += 0.5) marcas.push(v);
  const horas = serie.filter((p) => new Date(p.ts).getMinutes() === 0 && new Date(p.ts).getHours() % 3 === 0);
  const pron = rio?.pronostico;
  const avisos = rio?.avisos || [];
  const actual = rio?.actual;
  const baja = rio?.tendencia?.direccion === "baja";
  const aviso = avisos.length ? avisos[0].texto : dias.map((d) => d.plea && d.plea.altura >= PLEAMAR_ALTA ? `Pleamar alta ${d.esHoy ? "hoy" : `el ${d.largo.toLowerCase()} ${d.num}`}: ${metros(d.plea.altura)} m a las ${d.plea.hora}` : "").find(Boolean) || "";
  return (
    <div style={{ width: 1920, height: 1080, padding: "52px 72px 40px", display: "flex", flexDirection: "column", gap: 30, background: "radial-gradient(1400px 800px at 50% 110%, rgba(59,100,246,0.10), transparent 60%), #08090d", overflow: "hidden" }}>
      <Encabezado titulo="EL RÍO" destaque="SAN FERNANDO" reloj={reloj} derecha1={fechaLarga(hoy)}
        derecha2={aviso ? <div className="tv-up" style={{ animationDelay: ".4s" }}><Aviso texto={aviso} tam={21} /></div> : <div style={{ fontSize: 20, color: GRIS }}>Mareógrafo del Servicio de Hidrografía Naval</div>} />
      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "minmax(0, 1.9fr) minmax(0, 1fr)", gap: 48 }}>
        <section className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 14, padding: "24px 28px 18px", borderRadius: 4, background: "rgba(160,176,210,0.045)", border: "1px solid rgba(160,176,210,0.12)", animationDelay: ".2s", minHeight: 0 }}>
          <div style={{ display: "flex", justifyContent: "space-between", gap: 20, alignItems: "center" }}>
            <div style={{ fontSize: 17, letterSpacing: ".26em", color: GRIS }}>ALTURA · ÚLTIMAS 24 H Y LO QUE VIENE</div>
            <div style={{ display: "flex", gap: 26, fontSize: 20, color: CLARO }}>
              <span><span style={{ display: "inline-block", width: 26, height: 3, background: "#7eb3ff", verticalAlign: "middle", marginRight: 8 }} />Medida</span>
              <span><span style={{ display: "inline-block", width: 26, borderTop: "2px dashed #c0c6d0", verticalAlign: "middle", marginRight: 8 }} />Tabla de marea</span>
            </div>
          </div>
          {serie.length > 1 ? (
            <svg viewBox={`0 0 ${W} ${H}`} style={{ width: "100%", flex: 1, minHeight: 0 }} preserveAspectRatio="xMidYMid meet">
              {marcas.map((v) => <g key={v}><line x1={PADL} x2={W - 10} y1={y(v)} y2={y(v)} stroke="rgba(160,176,210,0.12)" /><text x={PADL - 12} y={y(v) + 6} textAnchor="end" fontSize="18" fill={GRIS2} fontFamily="Outfit">{metros(v).replace(/,00$|0$/, "")} m</text></g>)}
              <line x1={PADL} x2={W - 10} y1={y(PLEAMAR_ALTA)} y2={y(PLEAMAR_ALTA)} stroke="rgba(103,232,249,0.35)" strokeDasharray="2 6" />
              {horas.map((p) => <text key={p.ts} x={x(p.ts)} y={H - 12} textAnchor="middle" fontSize="18" fill={GRIS2} fontFamily="Outfit">{String(new Date(p.ts).getHours()).padStart(2, "0")} h</text>)}
              <path d={linea("tabla")} fill="none" stroke="#c0c6d0" strokeWidth="2" strokeDasharray="7 7" opacity=".7" />
              <path className="tv-draw" d={linea("medida")} fill="none" stroke="#7eb3ff" strokeWidth="4" strokeLinejoin="round" />
              {ultimo && <>
                <line x1={x(ultimo.ts)} x2={x(ultimo.ts)} y1={PADT - 10} y2={H - PADB} stroke="#7eb3ff" strokeDasharray="3 5" opacity=".6" />
                <text x={x(ultimo.ts)} y={PADT - 16} textAnchor="middle" fontSize="16" letterSpacing="3" fill="#7eb3ff" fontFamily="Outfit">AHORA</text>
                <circle cx={x(ultimo.ts)} cy={y(ultimo.medida)} r="8" fill="#eef1f6" />
              </>}
            </svg>
          ) : <div style={{ flex: 1, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 22, color: GRIS }}>Sin datos del mareógrafo</div>}
        </section>

        <aside style={{ display: "flex", flexDirection: "column", gap: 22, minHeight: 0 }}>
          <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 6, animationDelay: ".3s" }}>
            <div style={{ fontSize: 17, letterSpacing: ".26em", color: GRIS }}>AHORA{actual?.hora ? ` · MEDIDO ${String(actual.hora).slice(11, 16)}` : ""}</div>
            <div style={{ display: "flex", alignItems: "center", gap: 24 }}>
              <div className="tvk-num" style={{ fontSize: 150, lineHeight: 1, fontWeight: 300 }}>{metros(actual?.altura)}<span style={{ fontSize: 50, color: GRIS }}> m</span></div>
              {rio?.tendencia && <div style={{ display: "flex", flexDirection: "column", alignItems: "center", color: baja ? "#a78bfa" : "#67e8f9", fontSize: 20, fontWeight: 600, letterSpacing: ".08em" }}>
                <svg width="44" height="44" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" style={{ transform: baja ? "none" : "rotate(180deg)" }}><path d="M12 5v14" /><path d="m19 12-7 7-7-7" /></svg>
                {baja ? "BAJANDO" : "SUBIENDO"}
              </div>}
            </div>
            {actual && <div style={{ fontSize: 22, color: CLARO }}>{Math.round((rio?.tendencia?.tasa || 0) * 100)} cm por hora · {Math.abs(Math.round((actual.altura - actual.tabla) * 100))} cm {actual.altura >= actual.tabla ? "por encima" : "por debajo"} de la tabla</div>}
          </div>
          {pron && (
            <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 12, padding: "22px 24px", borderRadius: 4, background: "rgba(103,232,249,0.05)", border: "1px solid rgba(103,232,249,0.22)", animationDelay: ".45s" }}>
              <div style={{ fontSize: 17, letterSpacing: ".26em", color: GRIS }}>PRONÓSTICO SHN · HOY</div>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
                {pron.extremos.slice(0, 2).map((e, i) => (
                  <div key={i}>
                    <div style={{ fontSize: 17, letterSpacing: ".14em", color: GRIS }}>{e.tipo}</div>
                    <div className="tvk-num" style={{ fontSize: 40, fontWeight: 300 }}>{e.hora}</div>
                    <div className="tvk-num" style={{ fontSize: 22, color: "#67e8f9" }}>{metros(e.altura)} m</div>
                  </div>
                ))}
              </div>
              {pron.correccion && <div style={{ fontSize: 19, color: CLARO, lineHeight: 1.35 }}>{pron.correccion.charAt(0) + pron.correccion.slice(1).toLowerCase().replace(/\s+/g, " ").replace(/\.-$/, ".")}</div>}
            </div>
          )}
          <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, animationDelay: ".6s" }}>
            <div style={{ fontSize: 17, letterSpacing: ".26em", color: GRIS }}>PLEAMAR DE LOS PRÓXIMOS DÍAS</div>
            {dias.map((d) => d.plea && (
              <div key={d.fecha} className="tvk-num" style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 22 }}>
                <span style={{ width: 90, color: d.esHoy ? "#7eb3ff" : CLARO }}>{d.esHoy ? "Hoy" : `${d.corto} ${d.num}`}</span>
                <span style={{ color: GRIS }}>{d.plea.hora}</span>
                <span style={{ marginLeft: "auto", color: d.plea.altura >= PLEAMAR_ALTA ? "#67e8f9" : "#eef1f6", fontWeight: d.plea.altura >= PLEAMAR_ALTA ? 600 : 400 }}>{metros(d.plea.altura)} m</span>
              </div>
            ))}
          </div>
          <div style={{ marginTop: "auto", fontSize: 18, color: GRIS }}>{avisos.length ? `${avisos.length} aviso${avisos.length > 1 ? "s" : ""} del SHN vigente${avisos.length > 1 ? "s" : ""}` : "Sin avisos de crecida del SHN"} · alerta de Prefectura en 3,00 m</div>
        </aside>
      </main>
      <Pie sigue={sigue} barra={barra} derecha="Fuente: Servicio de Hidrografía Naval · cada 10 min" />
    </div>
  );
}
