// Las tres placas de la TV de Oficina Técnica, a 1920×1080 (la pantalla las escala).
// La tele es de 32" y se mira desde lejos: nada importante va por debajo de ~40 px
// y lo chico (proveedor, fuentes) no baja de 22 px. En la tele todo sale al 71 %.
import LogoK from "@/components/ui/LogoK";
import { Cielo, CieloPintado, Dibujo, FondoFeriadoFila, IconoClima } from "./FondosTv";
import { COLOR_FERIADO, correccionEnPalabras, faltaTexto, metros, PLEAMAR_ALTA, proximosExtremos, tintaCielo } from "./logicaTv";

const GRIS = "#a3aab7", GRIS2 = "#7d8594", CLARO = "#c9ced8";
// Lo que se carga (el título del movimiento) va del mismo tamaño que la obra y casi blanco:
// en gris y más chico no se leía desde el fondo de la oficina.
const TITULO = "#dfe3ea";
const CLIMA_NOMBRE = { lluvia: "Lluvia", tormenta: "Tormenta", nublado: "Nublado", sol: "Soleado" };
// Aire Azimut (como Listas de compras): blanco, tres grises por opacidad y líneas finas.
const FONDO = "#0b0e14", BLANCO = "#ffffff", T2 = "rgba(255,255,255,0.74)", T3 = "rgba(255,255,255,0.52)", LINEA = "rgba(255,255,255,0.16)";

// Encabezado: la marca (monograma + KLASE A) y el reloj. Título sólo en las placas
// que no son la semana («HOY», «LUNES 14», «EL RÍO»): la semana se sobreentiende.
function Encabezado({ titulo, reloj }) {
  return (
    <header style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 40, paddingBottom: 16, borderBottom: `1px solid ${LINEA}` }}>
      <div className="tv-up" style={{ display: "flex", alignItems: "center", gap: 28, minWidth: 0 }}>
        <LogoK size={86} titulo="Klase A" />
        <span style={{ fontSize: 40, letterSpacing: ".32em", fontWeight: 500, whiteSpace: "nowrap" }}>KLASE A</span>
        {titulo && <>
          <span style={{ width: 1, height: 64, background: LINEA, flex: "none" }} />
          <h1 className="tvk-cortar" style={{ margin: 0, fontSize: 66, lineHeight: 1, fontWeight: 600, letterSpacing: ".06em" }}>{titulo}</h1>
        </>}
      </div>
      <div className="tv-up tvk-num" style={{ fontSize: 116, lineHeight: 0.9, fontWeight: 400, flex: "none", animationDelay: ".1s" }}>{reloj}</div>
    </header>
  );
}

function Pie({ sigue, barra }) {
  return (
    <footer style={{ display: "flex", alignItems: "center", gap: 24, fontSize: 22, letterSpacing: ".18em", color: T3 }}>
      <span style={{ whiteSpace: "nowrap", fontWeight: 600 }}>{sigue}</span>
      <div style={{ flex: 1, height: 2, background: LINEA, overflow: "hidden" }}>
        <div className="tv-bar" style={{ height: "100%", background: BLANCO, animationDuration: `${barra}s` }} />
      </div>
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
  return (
    <div style={{ width: 1920, height: 1080, padding: "44px 60px 30px", display: "flex", flexDirection: "column", gap: 14, background: FONDO, overflow: "hidden" }}>
      <Encabezado reloj={reloj} />
      <main style={{ flex: 1, minHeight: 0, display: "flex", flexDirection: "column", gap: 12 }}>
        {dias.map((d, i) => <FilaDia key={d.fecha} d={d} i={i} />)}
      </main>
      <Pie sigue={sigue} barra={barra} />
    </div>
  );
}

// Sobre un cielo claro (sol, nublado) los colores de la app no se leen: van sus versiones profundas.
const PROFUNDO = { "#7eb3ff": "#1d4ed8", "#a78bfa": "#6d28d9", "#67e8f9": "#0e7490", "#34d399": "#047857", "#5eead4": "#0f766e", "#fb923c": "#c2410c" };
const COLOR_VEH_PROFUNDO = { grua: "#0e7490", hidrogrua: "#0f766e", camion: "#6d28d9", flete: "#1d4ed8", moto: "#c2410c" };
const tonos = (claro) => claro
  ? { t1: "#0b2036", t2: "rgba(11,32,54,0.74)", linea: "rgba(11,32,54,0.2)", aviso: "#6d28d9", sombra: "none" }
  : { t1: BLANCO, t2: "rgba(255,255,255,0.8)", linea: "rgba(255,255,255,0.2)", aviso: "#ddd6fe", sombra: "0 2px 10px rgba(0,0,0,0.35)" };

function FilaDia({ d, i }) {
  const n = d.movs.length;
  const fer = d.feriado;
  const colorFer = fer ? COLOR_FERIADO[fer.animacion] : null;
  // «LUNES» arriba de «LUN 14» repetía: el rótulo queda sólo para HOY y FERIADO.
  const tag = fer ? "FERIADO" : d.esHoy ? "HOY" : "";
  const oscuro = "#0b0e14";
  // Dos movimientos como mucho: con tres no entra el título. Si hay más, «+N» y el día
  // tiene su propia placa (MOVIMIENTOS_DIA_CARGADO).
  const visibles = n > 2 ? d.movs.slice(0, 2) : d.movs;
  const tipo = d.clima?.tipo;
  // Toda la fila es el cielo del día: la letra se adapta (oscura en los claros).
  const claro = !!d.clima && tintaCielo(tipo) !== BLANCO;
  const tn = tonos(claro);
  return (
    <section className="tv-slide" style={{ position: "relative", flex: n || fer ? "1.55 1 0" : "1 1 0", minHeight: 150, borderRadius: 3, overflow: "hidden", color: tn.t1, textShadow: tn.sombra, animationDelay: `${0.15 + i * 0.08}s` }}>
      <CieloPintado tipo={tipo} intensidad={d.clima?.lluvia} semilla={d.num} solX="94%" tamSol={54} />
      {fer && <FondoFeriadoFila tipo={fer.animacion} w={1800} h={200} />}
      <div style={{ position: "relative", height: "100%", display: "grid", gridTemplateColumns: "250px minmax(0, 1fr) 470px" }}>
        <div style={{ display: "flex", flexDirection: "column", justifyContent: "center", gap: 8, padding: "0 26px", minWidth: 0, ...(d.esHoy ? { background: BLANCO, color: oscuro, textShadow: "none" } : { borderRight: `1px solid ${tn.linea}` }) }}>
          {tag && <span style={{ fontSize: 24, letterSpacing: ".3em", fontWeight: 700, color: fer && !d.esHoy && !claro ? colorFer : "inherit" }}>{tag}</span>}
          <span style={{ fontSize: 58, lineHeight: 1, fontWeight: 600, letterSpacing: ".02em", whiteSpace: "nowrap" }}>{d.corto.toUpperCase()} <span style={{ fontWeight: 400 }}>{d.num}</span></span>
          {fer && n > 0 && <span className="tvk-cortar" style={{ fontSize: 22, fontWeight: 600 }}>{fer.nombre}</span>}
          {!fer && d.noLaborable && <span className="tvk-cortar" style={{ fontSize: 22, fontWeight: 500 }}>No laborable</span>}
          {d.avisoCorto && <span style={{ display: "flex", alignItems: "center", gap: 8, marginTop: 2, fontSize: 21, fontWeight: 700, whiteSpace: "nowrap", color: d.esHoy ? "#6d28d9" : tn.aviso }}><Alerta tam={24} color={d.esHoy ? "#6d28d9" : tn.aviso} />{d.avisoCorto}</span>}
        </div>

        <div style={{ display: "flex", alignItems: "stretch", padding: "14px 0", minWidth: 0 }}>
          {fer && !n && (
            <div className="tv-up" style={{ display: "flex", alignItems: "center", gap: 22, padding: "0 30px", animationDelay: ".9s" }}>
              <span style={{ fontSize: 52, fontWeight: 600, letterSpacing: ".02em" }}>{fer.nombre}</span>
            </div>
          )}
          {visibles.map((m, j) => <MovimientoFila key={m.id || j} m={m} claro={claro} tn={tn} solo={n === 1} ultimo={j === visibles.length - 1 && n <= 2} delay={0.7 + i * 0.08 + j * 0.08} />)}
          {n > visibles.length && (
            <div style={{ alignSelf: "center", display: "flex", flexDirection: "column", alignItems: "center", padding: "0 26px", whiteSpace: "nowrap" }}>
              <span style={{ fontSize: 52, fontWeight: 600 }}>+{n - visibles.length}</span>
              <span style={{ fontSize: 22, letterSpacing: ".2em", fontWeight: 700, color: tn.t2 }}>MÁS</span>
            </div>
          )}
        </div>

        <div className="tvk-num" style={{ display: "flex", flexDirection: "column", justifyContent: "center", alignItems: "flex-start", gap: 2, padding: "0 28px", borderLeft: `1px solid ${tn.linea}`, whiteSpace: "nowrap" }}>
          {d.clima ? <>
            <div style={{ fontSize: 64, lineHeight: 1, fontWeight: 500 }}>{d.clima.max}°</div>
            {/* El cielo ya dice si es sol o tormenta: sólo la lluvia en números. */}
            <div style={{ fontSize: 28, fontWeight: 600 }}>{d.clima.lluvia} % de lluvia</div>
          </> : null}
          {d.plea && <div style={{ fontSize: 28, fontWeight: 500 }}>Pleamar {d.plea.hora} · <b style={{ fontWeight: 700 }}>{metros(d.plea.altura)} m</b></div>}
        </div>
      </div>
    </section>
  );
}

function MovimientoFila({ m, claro, tn, solo, ultimo, delay }) {
  const colorEstado = claro ? PROFUNDO[m.estadoColor] || m.estadoColor : m.estadoColor;
  return (
    <div className="tv-up" style={{ flex: "1 1 0", minWidth: 0, maxWidth: solo ? 1100 : 620, display: "flex", flexDirection: "column", justifyContent: "center", gap: 4, padding: "0 30px", borderRight: ultimo ? "none" : `1px solid ${tn.linea}`, animationDelay: `${delay}s`, filter: m.realizado ? "opacity(0.5)" : "none" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
        <span className="tvk-num" style={{ fontSize: 50, lineHeight: 1, fontWeight: 600 }}>{m.hora}</span>
        <Dibujo tipo={m.dibujo} ancho={84} color={claro ? COLOR_VEH_PROFUNDO[m.dibujo] : undefined} />
      </div>
      <div className="tvk-cortar" style={{ fontSize: 40, lineHeight: 1.12 }}>
        <span style={{ fontWeight: 700 }}>{m.obra || m.titulo}</span>{m.obra && <span style={{ fontWeight: 500 }}> {m.titulo}</span>}
      </div>
      <div style={{ display: "flex", alignItems: "baseline", gap: 16, minWidth: 0 }}>
        <span className="tvk-cortar" style={{ flex: 1, minWidth: 0, fontSize: 26, fontWeight: 500, color: m.union ? tn.aviso : tn.t2 }}>{m.union || m.recursos}{solo && !m.union && m.ruta && <span> · {m.ruta}</span>}</span>
        <span style={{ flex: "none", display: "inline-flex", alignItems: "center", gap: 9, fontSize: 21, letterSpacing: ".14em", fontWeight: 700, color: colorEstado, whiteSpace: "nowrap", textShadow: "none" }}>
          <span style={{ width: 10, height: 10, borderRadius: "50%", background: colorEstado }} />{m.estado.toUpperCase()}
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
      <Encabezado titulo={titulo} reloj={reloj} />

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
              <article key={m.id || i} className="tv-up" style={{ flex: compacto ? "1 1 0" : "none", minHeight: 0, display: "grid", gridTemplateColumns: compacto ? "150px 100px minmax(0, 1fr) auto" : "190px 140px minmax(0, 1fr) auto", gap: 22, alignItems: "center", padding: compacto ? "6px 24px 6px 20px" : "20px 28px 20px 24px", borderRadius: 3, background: resaltar ? "rgba(255,255,255,0.07)" : "transparent", borderBottom: `1px solid ${LINEA}`, animationDelay: `${0.45 + i * 0.1}s`, filter: pasado ? "opacity(0.45)" : "none", overflow: "hidden" }}>
                <div className="tvk-num" style={{ fontSize: compacto ? 56 : 72, lineHeight: 1, fontWeight: 600 }}>{m.hora}</div>
                <Dibujo tipo={m.dibujo} ancho={compacto ? 100 : 140} />
                <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 42 : 50, fontWeight: 700, lineHeight: 1.1 }}>{m.obra || m.titulo}{m.obra && <span style={{ fontWeight: 500 }}> {m.titulo}</span>}</div>
                  <div className="tvk-cortar" style={{ fontSize: compacto ? 26 : 30, fontWeight: 500, color: T2 }}>{m.recursos}{m.ruta && <span> · {m.ruta}</span>}</div>
                </div>
                <div style={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 6 }}>
                  <span style={{ display: "inline-flex", alignItems: "center", gap: 10, fontSize: 23, letterSpacing: ".14em", fontWeight: 700, color: m.estadoColor, whiteSpace: "nowrap" }}><span style={{ width: 12, height: 12, borderRadius: "50%", background: m.estadoColor }} />{m.estado.toUpperCase()}</span>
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
                <div style={{ fontSize: 76, lineHeight: 1, fontWeight: 500 }}>{d.clima.max}° <span style={{ fontSize: 44, fontWeight: 400, opacity: 0.75 }}>/ {d.clima.min}°</span></div>
                <div style={{ fontSize: 30, fontWeight: 600 }}>{d.clima.lluvia} % de lluvia</div>
                <div style={{ fontSize: 30, fontWeight: 500 }}>Viento {Math.round(d.clima.viento)} km/h</div>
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
          <div className="tvk-num" style={{ fontSize: 96, lineHeight: 1, fontWeight: 500 }}>{metros(actual.altura)}<span style={{ fontSize: 40, color: GRIS }}> m</span></div>
          {rio?.tendencia && <div style={{ display: "flex", alignItems: "center", gap: 6, fontSize: 30, color: baja ? "#a78bfa" : "#67e8f9", fontWeight: 500 }}>
            <Flecha baja={baja} tam={40} /> {baja ? "Baja" : "Sube"}
          </div>}
        </div>
      ) : d.plea ? (
        <div style={{ display: "flex", alignItems: "baseline", gap: 16 }}>
          <div className="tvk-num" style={{ fontSize: 96, lineHeight: 1, fontWeight: 500 }}>{metros(d.plea.altura)}<span style={{ fontSize: 40, color: GRIS }}> m</span></div>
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
// Rehecha el 11/12 porque «no se entendía»: una regla con el agua a la altura de ahora,
// lo que viene (bajamar/pleamar y cuánto falta), el día en un gráfico con palabras
// simples («lo que midió», «lo que se espera») y las pleamares de la semana en barras.
const REGLA_TOPE = 3.4; // m: un poco arriba del alerta de Prefectura (3,00 m)
const AGUA = "linear-gradient(180deg, #38bdf8 0%, #2563eb 45%, #1e3a8a 100%)";

function Regla({ altura }) {
  const pct = (v) => `${Math.max(0, Math.min(1, v / REGLA_TOPE)) * 100}%`;
  const marcas = [0.5, 1, 1.5, 2, 2.5, 3];
  return (
    <div className="tv-up" style={{ position: "relative", height: "100%", borderRadius: 3, overflow: "hidden", background: "rgba(255,255,255,0.03)", border: `1px solid ${LINEA}`, animationDelay: ".2s" }}>
      {altura != null && (
        <div className="tv-sube" style={{ position: "absolute", left: 0, right: 0, bottom: 0, height: pct(altura), background: AGUA }}>
          <svg className="c-ola" viewBox="0 0 600 30" preserveAspectRatio="none" style={{ position: "absolute", left: 0, top: -18, width: "200%", height: 30 }}>
            <path d="M0 15 Q75 0 150 15 T300 15 T450 15 T600 15 V30 H0 Z" fill="#38bdf8" />
          </svg>
        </div>
      )}
      {marcas.map((v) => (
        <div key={v} style={{ position: "absolute", left: 0, right: 0, bottom: pct(v), height: 0 }}>
          <div style={{ position: "absolute", left: 0, width: Number.isInteger(v) ? 46 : 26, borderTop: `2px solid ${v <= (altura ?? 0) ? "rgba(255,255,255,0.55)" : "rgba(255,255,255,0.3)"}` }} />
          {Number.isInteger(v) && v < 3 && <span className="tvk-num" style={{ position: "absolute", left: 56, top: -16, fontSize: 26, color: T2 }}>{v} m</span>}
        </div>
      ))}
      <div style={{ position: "absolute", left: 0, right: 0, bottom: pct(3), borderTop: "3px dashed #f87171" }}>
        <span style={{ position: "absolute", right: 14, top: -34, fontSize: 20, letterSpacing: ".16em", fontWeight: 600, color: "#fca5a5" }}>ALERTA 3,00 m</span>
      </div>
      <div style={{ position: "absolute", left: 0, right: 0, bottom: pct(PLEAMAR_ALTA), borderTop: "2px dashed rgba(103,232,249,0.7)" }}>
        <span style={{ position: "absolute", right: 14, top: -32, fontSize: 20, letterSpacing: ".16em", fontWeight: 600, color: "#a5f3fc" }}>ALTA 1,60 m</span>
      </div>
    </div>
  );
}

const Flechita = ({ baja, tam = 54, color }) => (
  <svg width={tam} height={tam} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" style={{ flex: "none", transform: baja ? "none" : "rotate(180deg)" }}><path d="M12 4v16" /><path d="m18 14-6 6-6-6" /></svg>
);

// Curva de -12 h a +12 h: lo medido (agua) y lo que se espera (pronóstico del SHN, o la tabla).
// Las mareas que vienen van escritas sobre la curva con cuánto falta: así no hacen falta tarjetas aparte.
function CurvaDelDia({ rio, proximos, ahora }) {
  const W = 980, H = 380, PADL = 70, PADR = 20, PADT = 96, PADB = 46;
  const t0 = ahora.getTime() - 12 * 3600_000, t1 = ahora.getTime() + 12 * 3600_000;
  const serie = (rio?.serie || []).map((p) => ({ ...p, ts: new Date(p.t).getTime() })).filter((p) => p.ts >= t0 && p.ts <= t1);
  const medidos = serie.filter((p) => p.medida != null);
  const ultimo = medidos[medidos.length - 1];
  // Lo que se espera: desde el último dato medido, pasando por las mareas del pronóstico.
  let espera = [];
  if (ultimo && proximos.length) {
    const pts = [{ ts: ultimo.ts, v: ultimo.medida }, ...proximos.filter((e) => e.cuando.getTime() <= t1).map((e) => ({ ts: e.cuando.getTime(), v: e.altura }))];
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i], b = pts[i + 1];
      for (let k = 0; k <= 20; k++) { const f = k / 20; espera.push({ ts: a.ts + (b.ts - a.ts) * f, v: a.v + (b.v - a.v) * (1 - Math.cos(Math.PI * f)) / 2 }); }
    }
  } else {
    espera = serie.filter((p) => !ultimo || p.ts >= ultimo.ts).map((p) => ({ ts: p.ts, v: p.tabla }));
  }
  const vmax = Math.max(2, ...medidos.map((p) => p.medida), ...espera.map((p) => p.v)) + 0.3;
  const x = (ts) => PADL + (ts - t0) / (t1 - t0) * (W - PADL - PADR);
  const y = (v) => PADT + (1 - v / vmax) * (H - PADT - PADB);
  const camino = (pts) => pts.map((p, i) => `${i ? "L" : "M"}${x(p.ts).toFixed(1)} ${y(p.v).toFixed(1)}`).join(" ");
  const ptsMedidos = medidos.map((p) => ({ ts: p.ts, v: p.medida }));
  const area = ptsMedidos.length > 1 ? `${camino(ptsMedidos)} L${x(ultimo.ts).toFixed(1)} ${y(0)} L${x(ptsMedidos[0].ts).toFixed(1)} ${y(0)} Z` : "";
  const horas = [];
  for (let h = Math.ceil(t0 / 10_800_000) * 10_800_000; h <= t1; h += 10_800_000) horas.push(h);
  const metrosEje = [];
  for (let v = 0; v <= vmax; v += 1) metrosEje.push(v);
  return (
    <svg viewBox={`0 0 ${W} ${H}`} style={{ width: "100%", flex: 1, minHeight: 0 }} preserveAspectRatio="xMidYMid meet">
      <defs><linearGradient id="tv-agua" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="#38bdf8" stopOpacity=".55" /><stop offset="1" stopColor="#1d4ed8" stopOpacity=".08" /></linearGradient></defs>
      {metrosEje.map((v) => <g key={v}><line x1={PADL} x2={W - PADR} y1={y(v)} y2={y(v)} stroke={LINEA} /><text x={PADL - 12} y={y(v) + 9} textAnchor="end" fontSize="26" fill={T3} fontFamily="Outfit">{v} m</text></g>)}
      {horas.map((h) => <text key={h} x={x(h)} y={H - 10} textAnchor="middle" fontSize="24" fill={T3} fontFamily="Outfit">{String(new Date(h).getHours()).padStart(2, "0")} h</text>)}
      {area && <path d={area} fill="url(#tv-agua)" />}
      {ptsMedidos.length > 1 && <path className="tv-draw" d={camino(ptsMedidos)} fill="none" stroke="#7eb3ff" strokeWidth="6" strokeLinejoin="round" />}
      {espera.length > 1 && <path d={camino(espera)} fill="none" stroke={BLANCO} strokeOpacity=".75" strokeWidth="4" strokeDasharray="10 10" />}
      <line x1={x(ahora.getTime())} x2={x(ahora.getTime())} y1={PADT - 10} y2={H - PADB} stroke={BLANCO} strokeOpacity=".5" strokeWidth="2" />
      {ultimo && <circle cx={x(ultimo.ts)} cy={y(ultimo.medida)} r="11" fill={BLANCO} />}
      {proximos.filter((e) => e.cuando.getTime() <= t1).map((e) => {
        const cx = x(e.cuando.getTime()), cy = y(e.altura), arriba = e.tipo === "pleamar";
        const ancla = cx > W - 170 ? "end" : cx < PADL + 170 ? "start" : "middle";
        const lx = ancla === "end" ? W - PADR : cx;
        const color = arriba ? "#a5f3fc" : "#ddd6fe";
        const y1 = arriba ? cy - 58 : cy + 46, y2 = y1 + 32;
        return (
          <g key={e.cuando.getTime()} fontFamily="Outfit">
            <circle cx={cx} cy={cy} r="11" fill={arriba ? "#67e8f9" : "#a78bfa"} />
            <text x={lx} y={y1} textAnchor={ancla} fontSize="32" fontWeight="700" fill={color}>{arriba ? "Pleamar" : "Bajamar"} {e.hora} · {metros(e.altura)} m</text>
            <text x={lx} y={y2} textAnchor={ancla} fontSize="26" fontWeight="500" fill={T2}>{faltaTexto(e.faltan)}</text>
          </g>
        );
      })}
    </svg>
  );
}

// Cada dato una sola vez (11/12): la regla muestra dónde está el agua, el número grande
// cuánto es y si sube o baja, la curva lo que pasó y lo que viene (con las mareas
// escritas encima) y la lista las pleamares de los días siguientes.
export function PlacaRio({ rio, dias, reloj, hoy, sigue, barra }) {
  const ahora = new Date();
  const actual = rio?.actual;
  const tend = rio?.tendencia;
  const baja = tend?.direccion === "baja";
  const quieto = tend && !/baja|sube/.test(tend.direccion || "");
  const proximos = proximosExtremos(rio, ahora, 3);
  const pron = rio?.pronostico;
  const avisos = rio?.avisos || [];
  const diferencia = actual && actual.tabla != null ? Math.round((actual.altura - actual.tabla) * 100) : null;
  const aviso = avisos.length ? avisos[0].texto
    : (pron?.fecha === hoy && correccionEnPalabras(pron?.correccion))
    || dias.map((d) => d.plea && d.plea.altura >= PLEAMAR_ALTA ? `Pleamar alta ${d.esHoy ? "hoy" : `el ${d.largo.toLowerCase()} ${d.num}`}: ${metros(d.plea.altura)} m` : "").find(Boolean) || "";
  const siguientes = dias.filter((d) => !d.esHoy && d.plea);
  const maxSemana = Math.max(2, ...siguientes.map((d) => d.plea.altura));
  return (
    <div style={{ width: 1920, height: 1080, padding: "44px 60px 30px", display: "flex", flexDirection: "column", gap: 20, background: FONDO, overflow: "hidden" }}>
      <Encabezado titulo="EL RÍO" reloj={reloj} />
      {aviso && <div className="tv-up" style={{ animationDelay: ".3s" }}><Aviso texto={aviso} tam={34} /></div>}
      <main style={{ flex: 1, minHeight: 0, display: "grid", gridTemplateColumns: "300px minmax(0, 1fr) 440px", gap: 44 }}>
        <Regla altura={actual?.altura ?? null} />

        <div style={{ display: "flex", flexDirection: "column", gap: 30, minHeight: 0 }}>
          <div className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 10, animationDelay: ".3s" }}>
            <div style={{ fontSize: 26, letterSpacing: ".3em", color: T2, fontWeight: 700 }}>AHORA</div>
            <div className="tvk-num" style={{ fontSize: 190, lineHeight: 0.85, fontWeight: 500 }}>{actual ? metros(actual.altura) : "—"}<span style={{ fontSize: 70, fontWeight: 400, color: T3 }}> m</span></div>
            {tend && !quieto && (
              <div style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 44, fontWeight: 700, color: baja ? "#c4b5fd" : "#67e8f9" }}>
                <Flechita baja={baja} tam={52} color="currentColor" />{baja ? "BAJANDO" : "SUBIENDO"}
                {tend.tasa != null && <span style={{ fontSize: 34, fontWeight: 500, color: T2 }}>· {Math.round(Math.abs(tend.tasa) * 100)} cm por hora</span>}
              </div>
            )}
            {/* Si el SHN ya avisa que viene más alto, la diferencia con la tabla sobra. */}
            {!aviso && diferencia != null && Math.abs(diferencia) >= 5 && (
              <div style={{ fontSize: 32, fontWeight: 500, color: T2 }}>{Math.abs(diferencia)} cm {diferencia > 0 ? "más alto" : "más bajo"} que la tabla de mareas</div>
            )}
          </div>
          <section className="tv-up" style={{ flex: 1, minHeight: 0, display: "flex", flexDirection: "column", gap: 6, animationDelay: ".45s" }}>
            <div style={{ display: "flex", alignItems: "center", gap: 30, fontSize: 26, fontWeight: 500, color: T2 }}>
              <span><span style={{ display: "inline-block", width: 36, height: 6, background: "#7eb3ff", verticalAlign: "middle", marginRight: 10 }} />Lo que midió</span>
              <span><span style={{ display: "inline-block", width: 36, borderTop: "4px dashed rgba(255,255,255,0.75)", verticalAlign: "middle", marginRight: 10 }} />Lo que se espera</span>
            </div>
            {(rio?.serie || []).length > 1 ? <CurvaDelDia rio={rio} proximos={proximos} ahora={ahora} />
              : <div style={{ flex: 1, display: "flex", alignItems: "center", justifyContent: "center", fontSize: 30, color: T3 }}>Sin datos del mareógrafo</div>}
          </section>
        </div>

        <section className="tv-up" style={{ display: "flex", flexDirection: "column", gap: 6, minHeight: 0, animationDelay: ".6s" }}>
          <div style={{ fontSize: 24, letterSpacing: ".3em", color: T2, fontWeight: 700, marginBottom: 8 }}>PLEAMARES</div>
          {siguientes.map((d) => {
            const alta = d.plea.altura >= PLEAMAR_ALTA;
            return (
              <div key={d.fecha} className="tvk-num" style={{ display: "flex", flexDirection: "column", gap: 10, padding: "14px 0 16px", borderBottom: `1px solid ${LINEA}` }}>
                <div style={{ display: "flex", alignItems: "baseline", gap: 18, fontSize: 38 }}>
                  <span style={{ fontWeight: 700, width: 150 }}>{d.corto} {d.num}</span>
                  <span style={{ fontWeight: 500, color: T2 }}>{d.plea.hora}</span>
                  <span style={{ marginLeft: "auto", fontWeight: 700, color: alta ? "#a5f3fc" : BLANCO }}>{metros(d.plea.altura)} m</span>
                </div>
                <div style={{ height: 12, borderRadius: 2, background: "rgba(255,255,255,0.08)", overflow: "hidden" }}>
                  <div className="tv-fill" style={{ height: "100%", width: `${Math.min(100, d.plea.altura / maxSemana * 100)}%`, background: alta ? "#67e8f9" : "#3b82f6" }} />
                </div>
              </div>
            );
          })}
        </section>
      </main>
      <Pie sigue={sigue} barra={barra} />
    </div>
  );
}
