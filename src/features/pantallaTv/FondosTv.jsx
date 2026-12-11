// Fondos animados de la TV: el cielo del día (lluvia, tormenta, nubes, sol) y los
// feriados (Navidad, Año Nuevo, fechas patrias, Carnaval y el resto).
import { CLIMAS, VEHICULOS } from "./dibujos";

const COLOR_VEHICULO = { grua: "#67e8f9", hidrogrua: "#5eead4", camion: "#a78bfa", flete: "#7eb3ff", moto: "#fb923c" };

export function Dibujo({ tipo, ancho = 68, color }) {
  const svg = VEHICULOS[tipo] || VEHICULOS.flete;
  return <span className="tvk-dibujo" style={{ width: ancho, height: ancho / 2, color: color || COLOR_VEHICULO[tipo] || "#969eac" }} dangerouslySetInnerHTML={{ __html: svg }} />;
}

export function IconoClima({ tipo, tam = 30 }) {
  return <span className="tvk-dibujo" style={{ width: tam, height: tam }} dangerouslySetInnerHTML={{ __html: CLIMAS[tipo] || CLIMAS.nublado }} />;
}

const azarCon = (s) => (i, k) => { const v = Math.sin((i + 1) * 12.9898 + (k + s * 7) * 78.233) * 43758.5453; return v - Math.floor(v); };
const NUBE = "M40 80 a30 30 0 0 1 4 -59 a40 40 0 0 1 74 -6 a32 32 0 0 1 52 22 a22 22 0 0 1 -6 43 z";

export function Cielo({ tipo = "nublado", intensidad = 50, semilla = 1, w = 340, h = 820 }) {
  const azar = azarCon(semilla);
  const inten = Math.max(0, Math.min(100, Number(intensidad) || 0));
  const llueve = tipo === "lluvia" || tipo === "tormenta";
  // Menos gotas que en el diseño: la tele es un equipo básico.
  const cantGotas = !llueve ? 0 : Math.min(60, Math.round(Math.max(6, (tipo === "tormenta" ? 46 : 38) * inten / 100) * w / 340));
  const fondos = {
    lluvia: "linear-gradient(180deg, rgba(126,179,255,0.10), transparent 70%)",
    tormenta: "linear-gradient(180deg, rgba(167,139,250,0.16), rgba(29,78,216,0.05) 60%, transparent)",
    nublado: "linear-gradient(180deg, rgba(192,198,208,0.07), transparent 65%)",
    sol: "linear-gradient(200deg, rgba(126,179,255,0.10), transparent 55%)",
  };
  const conSol = tipo === "sol" || tipo === "nublado";
  return (
    <div style={{ position: "absolute", inset: 0, overflow: "hidden", background: fondos[tipo] || "transparent", pointerEvents: "none", "--nube-hasta": `${w + 220}px` }} aria-hidden="true">
      {conSol && <>
        <div className="c-latido" style={{ position: "absolute", right: -140, top: -140, width: 360, height: 360, borderRadius: "50%", background: "radial-gradient(circle, rgba(238,241,246,0.22) 0%, rgba(126,179,255,0.10) 38%, transparent 68%)" }} />
        <svg className="c-giro" style={{ position: "absolute", right: -150, top: -150, width: 380, height: 380 }} viewBox="-100 -100 200 200">
          {Array.from({ length: 12 }, (_, i) => <line key={i} x1="0" y1="-46" x2="0" y2={i % 2 ? -70 : -86} stroke="rgba(238,241,246,0.20)" strokeWidth="3" strokeLinecap="round" transform={`rotate(${i * 30})`} />)}
          <circle cx="0" cy="0" r="30" fill="rgba(238,241,246,0.10)" stroke="rgba(238,241,246,0.35)" strokeWidth="2" />
        </svg>
      </>}
      {Array.from({ length: tipo === "sol" ? 0 : tipo === "nublado" ? 4 : 3 }, (_, i) => {
        const nw = Math.round(180 + azar(i, 6) * 140);
        const dur = Math.round(45 + azar(i, 7) * 40);
        return (
          <svg key={`n${i}`} className="c-nube" viewBox="0 0 200 90" style={{ position: "absolute", left: 0, top: Math.round(llueve ? -20 + azar(i, 8) * 70 : 20 + azar(i, 8) * h * 0.55), width: nw, height: Math.round(nw * 0.45), animationDuration: `${dur}s`, animationDelay: `${-Math.round(azar(i, 9) * dur)}s`, opacity: llueve ? 0.9 : 0.75 }}>
            <path d={NUBE} fill={tipo === "tormenta" ? "rgba(167,139,250,0.13)" : llueve ? "rgba(126,179,255,0.10)" : "rgba(192,198,208,0.09)"} />
          </svg>
        );
      })}
      {Array.from({ length: cantGotas }, (_, i) => {
        const dur = (tipo === "tormenta" ? 0.55 : 0.75) + azar(i, 2) * 0.5;
        return <div key={`g${i}`} className={h > 300 ? "c-lluvia" : "c-lluvia-corta"} style={{ position: "absolute", top: 0, left: `${Math.round(azar(i, 1) * 1100) / 10}%`, width: 2, height: Math.round(36 + azar(i, 3) * 60), borderRadius: 2, background: `linear-gradient(180deg, transparent, ${tipo === "tormenta" ? "rgba(167,139,250,0.7)" : "rgba(126,179,255,0.75)"})`, opacity: 0.35 + azar(i, 5) * 0.5, animationDuration: `${dur.toFixed(2)}s`, animationDelay: `${(-azar(i, 4) * dur * 3).toFixed(2)}s` }} />;
      })}
      {tipo === "tormenta" && <>
        <div className="c-flash" style={{ position: "absolute", inset: 0, background: "radial-gradient(120% 70% at 50% 0%, rgba(214,222,255,0.55), rgba(167,139,250,0.18) 55%, transparent 80%)", animationDelay: `${(-azar(0, 11) * 7).toFixed(2)}s` }} />
        <svg className="c-flash" viewBox="0 0 40 100" style={{ position: "absolute", left: `${Math.round(15 + azar(0, 12) * 55)}%`, top: 18, width: 70, height: 170, animationDelay: `${(-azar(0, 11) * 7).toFixed(2)}s` }}>
          <path d="M26 0 L8 46 H20 L10 100 L34 36 H22 L32 0 Z" fill="rgba(103,232,249,0.85)" />
        </svg>
      </>}
    </div>
  );
}

const PALETA = {
  navidad: ["#34d399", "#f472b6", "#67e8f9", "#a78bfa", "#eef1f6"],
  anio: ["#67e8f9", "#a78bfa", "#f472b6", "#34d399", "#7eb3ff"],
  patria: ["#75aadb", "#eef1f6"],
  carnaval: ["#f472b6", "#67e8f9", "#a78bfa", "#34d399", "#fb923c"],
  otro: ["#7eb3ff", "#a78bfa", "#67e8f9"],
};

function Chispas({ pal, azar, cantidad = 10 }) {
  return Array.from({ length: cantidad }, (_, i) => {
    const tam = Math.round(10 + azar(i, 6) * 14);
    return (
      <svg key={`c${i}`} className="f-chispa" viewBox="-10 -10 20 20" width={tam} height={tam} style={{ position: "absolute", left: `${Math.round(5 + azar(i, 1) * 85)}%`, top: `${Math.round(20 + azar(i, 2) * 70)}%`, animationDelay: `${(-azar(i, 7) * 2.2).toFixed(2)}s` }}>
        <path d="M0 -10 Q1.2 -1.2 10 0 Q1.2 1.2 0 10 Q-1.2 1.2 -10 0 Q-1.2 -1.2 0 -10 Z" fill={i % 3 === 0 ? pal[1] : "rgba(238,241,246,0.8)"} />
      </svg>
    );
  });
}

function Papelitos({ colores, azar, cantidad = 14 }) {
  return Array.from({ length: cantidad }, (_, i) => (
    <div key={`p${i}`} className="f-cae" style={{ position: "absolute", top: 0, left: `${Math.round(azar(i, 3) * 100)}%`, width: 9, height: 5, borderRadius: 1, background: colores[i % colores.length], opacity: 0.8, animationDuration: `${(6 + azar(i, 4) * 4).toFixed(1)}s`, animationDelay: `${(-azar(i, 5) * 9).toFixed(1)}s` }} />
  ));
}

// Versión acostada, para la fila de un día en la semana (todo el ancho, poco alto).
export function FondoFeriadoFila({ tipo = "otro", w = 1800, h = 200 }) {
  const azar = azarCon(5);
  const pal = PALETA[tipo] || PALETA.otro;
  const fondos = {
    navidad: "linear-gradient(90deg, rgba(52,211,153,0.10), transparent 55%, rgba(244,114,182,0.08))",
    anio: "radial-gradient(70% 120% at 50% 40%, rgba(167,139,250,0.16), transparent 70%)",
    patria: "linear-gradient(90deg, rgba(117,170,219,0.16), transparent 60%)",
    carnaval: "radial-gradient(70% 120% at 50% 40%, rgba(244,114,182,0.14), transparent 70%)",
    otro: "radial-gradient(70% 120% at 50% 40%, rgba(126,179,255,0.12), transparent 70%)",
  };
  const focos = Array.from({ length: 22 }, (_, i) => {
    const t = (i + 0.5) / 22;
    return { x: Math.round(t * w), y: Math.round(10 + 22 * Math.sin(t * Math.PI * 6) ** 2) };
  });
  return (
    <div style={{ position: "absolute", inset: 0, overflow: "hidden", background: fondos[tipo], pointerEvents: "none" }} aria-hidden="true">
      {tipo === "navidad" && <>
        <svg style={{ position: "absolute", left: 0, top: 0 }} width={w} height="50" viewBox={`0 0 ${w} 50`}>
          <path d={focos.map((p, i) => `${i ? "L" : "M"}${p.x} ${p.y}`).join(" ")} fill="none" stroke="rgba(160,176,210,0.3)" strokeWidth="1.5" />
          {focos.map((p, i) => (
            <g key={i}>
              <circle className="f-titila" cx={p.x} cy={p.y} r="10" fill={pal[i % 4]} opacity=".25" style={{ animationDelay: `${(-(i * 0.37) % 1.6).toFixed(2)}s` }} />
              <circle className="f-titila" cx={p.x} cy={p.y} r="5" fill={pal[i % 4]} style={{ animationDelay: `${(-(i * 0.37) % 1.6).toFixed(2)}s` }} />
            </g>
          ))}
        </svg>
        <svg style={{ position: "absolute", right: 600, bottom: 0 }} width={Math.round(h * 0.9)} height={h} viewBox="0 0 340 360" preserveAspectRatio="xMidYMax meet">
          <path d="M170 60 L250 170 H214 L280 260 H232 L300 340 H40 L108 260 H60 L126 170 H90 Z" fill="rgba(52,211,153,0.07)" stroke="rgba(52,211,153,0.45)" strokeWidth="3" strokeLinejoin="round" />
          {[[150, 120], [196, 132], [128, 205], [176, 214], [224, 198], [100, 292], [146, 300], [196, 296], [246, 288]].map(([x, y], i) => (
            <circle key={i} className="f-titila" cx={x} cy={y} r="7" fill={pal[(i + 1) % 4]} style={{ animationDelay: `${(-(i * 0.53) % 1.6).toFixed(2)}s` }} />
          ))}
          <path className="f-brilla" d="M170 22 l9 20 21 2 -16 14 5 21 -19 -11 -19 11 5 -21 -16 -14 21 -2 z" fill="rgba(238,241,246,0.85)" />
        </svg>
      </>}
      {tipo === "anio" && [[0.42, 0.45, 0], [0.58, 0.35, 0.8], [0.70, 0.55, 1.6], [0.50, 0.6, 2.4]].map(([fx, fy, del], i) => {
        const tam = Math.round(h * 0.75), x = Math.round(fx * w), y = Math.round(fy * h), color = pal[i % pal.length];
        return (
          <svg key={i} className="f-estalla" viewBox="-100 -100 200 200" width={tam} height={tam} style={{ position: "absolute", left: x - tam / 2, top: y - tam / 2, animationDelay: `${-del}s` }}>
            {Array.from({ length: 14 }, (_, r) => (
              <g key={r} transform={`rotate(${Math.round(r * 360 / 14)})`}>
                <line x1="0" y1="-22" x2="0" y2="-88" stroke={color} strokeWidth="4" strokeLinecap="round" />
                <circle cx="0" cy="-96" r="5" fill={color} />
              </g>
            ))}
          </svg>
        );
      })}
      {tipo === "patria" && <>
        <div style={{ position: "absolute", right: 600, top: Math.round(h / 2 - 66), display: "flex", opacity: 0.75 }}>
          {Array.from({ length: 14 }, (_, i) => (
            <div key={i} className="f-onda" style={{ width: 14, display: "flex", flexDirection: "column", animationDelay: `${(-i * 0.13).toFixed(2)}s` }}>
              <div style={{ height: 40, background: "#75aadb" }} />
              <div style={{ height: 40, background: "#eef1f6" }} />
              <div style={{ height: 40, background: "#75aadb" }} />
            </div>
          ))}
        </div>
        <Papelitos colores={["#75aadb", "#eef1f6"]} azar={azar} cantidad={20} />
      </>}
      {tipo === "carnaval" && <Papelitos colores={pal} azar={azar} cantidad={30} />}
      {tipo !== "patria" && tipo !== "carnaval" && <Chispas pal={pal} azar={azar} cantidad={16} />}
    </div>
  );
}

// ── Cielo pintado (modelo «cada día con su cielo», 11/12) ─────────────────────
// La fila del día es una franja de cielo según el pronóstico: celeste con sol amarillo,
// gris con nubes, lluvia o tormenta con rayo. El amarillo va sólo en el sol (Ezequiel
// no quiere amarillo en la interfaz, pero el sol lo pidió así).
// La fila entera es el cielo (sin velo oscuro, 11/12): claros con letra oscura y grises con letra blanca.
const CIELO_PINTADO = { sol: ["#4ea3e4", "#b3def7"], nublado: ["#a3b3c2", "#d6dee6"], lluvia: ["#46525e", "#6a7783"], tormenta: ["#1f2630", "#3d4653"] };
const SIN_CIELO = ["#1b222c", "#2c3541"];
const AMARILLO_SOL = "#ffcf33";
const NUBE_CIELO = { nublado: "#f4f7fa", lluvia: "#c3ccd5", tormenta: "#5c6776" };

function SolPintado({ tam, x, y, apagado }) {
  return (
    <div style={{ position: "absolute", left: x, top: y, width: 0, height: 0, opacity: apagado ? 0.9 : 1 }}>
      <div className="c-latido" style={{ position: "absolute", left: -tam * 1.9, top: -tam * 1.9, width: tam * 3.8, height: tam * 3.8, borderRadius: "50%", background: `radial-gradient(circle, rgba(255,247,194,0.9) 0%, rgba(255,207,51,0.42) 30%, rgba(255,207,51,0) 68%)` }} />
      {!apagado && (
        <svg className="c-giro" viewBox="-100 -100 200 200" style={{ position: "absolute", left: -tam, top: -tam, width: tam * 2, height: tam * 2 }}>
          {Array.from({ length: 12 }, (_, i) => <line key={i} x1="0" y1="-66" x2="0" y2="-92" stroke={AMARILLO_SOL} strokeWidth="9" strokeLinecap="round" transform={`rotate(${i * 30})`} />)}
        </svg>
      )}
      <div style={{ position: "absolute", left: -tam * 0.5, top: -tam * 0.5, width: tam, height: tam, borderRadius: "50%", background: AMARILLO_SOL }} />
    </div>
  );
}

export function CieloPintado({ tipo, intensidad = 50, semilla = 1, solX = "79.5%", tamSol = 64 }) {
  const azar = azarCon(semilla);
  const [a, b] = CIELO_PINTADO[tipo] || SIN_CIELO;
  const llueve = tipo === "lluvia" || tipo === "tormenta";
  const inten = Math.max(0, Math.min(100, Number(intensidad) || 0));
  const gotas = llueve ? Math.min(40, Math.round(14 + inten * 0.3)) : 0;
  const colorNube = NUBE_CIELO[tipo];
  return (
    <div style={{ position: "absolute", inset: 0, overflow: "hidden", background: `linear-gradient(180deg, ${a}, ${b})`, pointerEvents: "none" }} aria-hidden="true">
      {tipo === "sol" && <SolPintado tam={tamSol} x={solX} y="46%" />}
      {tipo === "nublado" && <SolPintado tam={Math.round(tamSol * 0.78)} x={`calc(${solX} + 30px)`} y="34%" apagado />}
      {/* Nubes que van y vienen sólo en el cielo abierto (a la derecha): cruzando toda la
          fila, por debajo del velo, Chrome dejaba rayitas blancas sueltas. */}
      {colorNube && [[0.46, 0.06, 110], [0.6, 0.6, 95]].map(([x, y, nw], i) => (
        <svg key={`n${i}`} className="c-vaiven" viewBox="0 0 200 90" style={{ position: "absolute", left: `${x * 100}%`, top: `${y * 100}%`, width: nw, height: Math.round(nw * 0.45), animationDuration: `${Math.round(9 + azar(i, 7) * 6)}s`, animationDelay: `${-Math.round(azar(i, 9) * 10)}s`, opacity: 0.6 }}>
          <path d={NUBE} fill={colorNube} />
        </svg>
      ))}
      {/* La nube fija al lado de la temperatura: el «ícono» del día, grande. */}
      {colorNube && (
        <svg viewBox="0 0 200 90" style={{ position: "absolute", left: `calc(${solX} - 80px)`, top: tipo === "nublado" ? "38%" : "16%", width: 130, height: 59 }}>
          <path d={NUBE} fill={colorNube} opacity={tipo === "tormenta" ? 1 : 0.95} />
        </svg>
      )}
      {Array.from({ length: gotas }, (_, i) => {
        const dur = (tipo === "tormenta" ? 0.55 : 0.75) + azar(i, 2) * 0.45;
        return <div key={`g${i}`} className="c-lluvia-corta" style={{ position: "absolute", top: 0, left: `${Math.round(azar(i, 1) * 1100) / 10}%`, width: 2, height: Math.round(22 + azar(i, 3) * 26), borderRadius: 2, background: "linear-gradient(180deg, rgba(219,231,245,0), rgba(219,231,245,0.75))", opacity: 0.25 + azar(i, 5) * 0.3, animationDuration: `${dur.toFixed(2)}s`, animationDelay: `${(-azar(i, 4) * dur * 3).toFixed(2)}s` }} />;
      })}
      {tipo === "tormenta" && <>
        <div className="c-flash" style={{ position: "absolute", inset: 0, background: "radial-gradient(60% 120% at 80% 0%, rgba(226,232,255,0.45), rgba(167,139,250,0.12) 55%, transparent 80%)", animationDelay: `${(-azar(0, 11) * 7).toFixed(2)}s` }} />
        <svg viewBox="0 0 40 100" style={{ position: "absolute", left: `calc(${solX} - 30px)`, top: "48%", width: 38, height: 84, filter: "drop-shadow(0 0 10px rgba(167,139,250,0.9))" }}>
          <path className="wx-flash" d="M26 0 L8 46 H20 L10 100 L34 36 H22 L32 0 Z" fill="#f5f3ff" />
        </svg>
      </>}
    </div>
  );
}
