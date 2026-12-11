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
  const cantGotas = !llueve ? 0 : Math.round(Math.max(6, (tipo === "tormenta" ? 46 : 38) * inten / 100) * w / 340);
  const fondos = {
    lluvia: "linear-gradient(180deg, rgba(126,179,255,0.10), transparent 70%)",
    tormenta: "linear-gradient(180deg, rgba(167,139,250,0.16), rgba(29,78,216,0.05) 60%, transparent)",
    nublado: "linear-gradient(180deg, rgba(192,198,208,0.07), transparent 65%)",
    sol: "linear-gradient(200deg, rgba(126,179,255,0.10), transparent 55%)",
  };
  const conSol = tipo === "sol" || tipo === "nublado";
  return (
    <div style={{ position: "absolute", inset: 0, overflow: "hidden", background: fondos[tipo] || "transparent", pointerEvents: "none" }} aria-hidden="true">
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

export function FondoFeriado({ tipo = "otro", w = 340 }) {
  const azar = azarCon(3);
  const pal = PALETA[tipo] || PALETA.otro;
  const fondos = {
    navidad: "linear-gradient(180deg, rgba(52,211,153,0.08), transparent 45%, rgba(244,114,182,0.06))",
    anio: "radial-gradient(120% 60% at 50% 30%, rgba(167,139,250,0.14), transparent 70%)",
    patria: "linear-gradient(180deg, rgba(117,170,219,0.12), transparent 60%)",
    carnaval: "radial-gradient(120% 60% at 50% 30%, rgba(244,114,182,0.12), transparent 70%)",
    otro: "radial-gradient(120% 60% at 50% 30%, rgba(126,179,255,0.10), transparent 70%)",
  };
  const curva = (y0, yc) => Array.from({ length: 9 }, (_, i) => {
    const t = (i + 0.5) / 9;
    return { x: Math.round(t * w), y: Math.round((1 - t) * (1 - t) * y0 + 2 * (1 - t) * t * yc + t * t * y0) };
  });
  return (
    <div style={{ position: "absolute", inset: 0, overflow: "hidden", background: fondos[tipo], pointerEvents: "none" }} aria-hidden="true">
      {tipo === "navidad" && <>
        <svg style={{ position: "absolute", left: 0, top: 160 }} width={w} height="140" viewBox={`0 0 ${w} 140`}>
          <path d={`M0 14 Q${w / 2} 110 ${w} 14`} fill="none" stroke="rgba(160,176,210,0.35)" strokeWidth="1.5" />
          <path d={`M0 44 Q${w / 2} 150 ${w} 44`} fill="none" stroke="rgba(160,176,210,0.25)" strokeWidth="1.5" />
          {[...curva(14, 110), ...curva(44, 150)].map((p, i) => (
            <g key={i}>
              <circle className="f-titila" cx={p.x} cy={p.y} r="11" fill={pal[i % 4]} opacity=".25" style={{ animationDelay: `${(-(i * 0.37) % 1.6).toFixed(2)}s` }} />
              <circle className="f-titila" cx={p.x} cy={p.y} r="5" fill={pal[i % 4]} style={{ animationDelay: `${(-(i * 0.37) % 1.6).toFixed(2)}s` }} />
            </g>
          ))}
        </svg>
        <svg style={{ position: "absolute", left: 0, bottom: 0 }} width={w} height="270" viewBox="0 0 340 360" preserveAspectRatio="xMidYMax meet">
          <path d="M170 60 L250 170 H214 L280 260 H232 L300 340 H40 L108 260 H60 L126 170 H90 Z" fill="rgba(52,211,153,0.06)" stroke="rgba(52,211,153,0.40)" strokeWidth="2" strokeLinejoin="round" />
          <path d="M163 340 v18 h14 v-18" fill="none" stroke="rgba(160,176,210,0.4)" strokeWidth="2" />
          {[[150, 120], [196, 132], [128, 205], [176, 214], [224, 198], [100, 292], [146, 300], [196, 296], [246, 288], [120, 250]].map(([x, y], i) => (
            <circle key={i} className="f-titila" cx={x} cy={y} r="4" fill={pal[(i + 1) % 4]} style={{ animationDelay: `${(-(i * 0.53) % 1.6).toFixed(2)}s` }} />
          ))}
          <path className="f-brilla" d="M170 22 l9 20 21 2 -16 14 5 21 -19 -11 -19 11 5 -21 -16 -14 21 -2 z" fill="rgba(238,241,246,0.85)" />
        </svg>
      </>}
      {tipo === "anio" && [[0.30, 250, 0], [0.74, 190, 0.8], [0.34, 700, 1.6], [0.74, 650, 2.4]].map(([fx, fy, del], i) => {
        const tam = 170 - i * 12, x = Math.round(fx * w), color = pal[i % pal.length];
        return (
          <div key={i}>
            <div className="f-sube" style={{ position: "absolute", left: x, top: fy, width: 2, height: 34, marginLeft: -1, borderRadius: 2, background: `linear-gradient(180deg, ${color}, transparent)`, animationDelay: `${-del}s` }} />
            <svg className="f-estalla" viewBox="-100 -100 200 200" width={tam} height={tam} style={{ position: "absolute", left: Math.round(x - tam / 2), top: Math.round(fy - tam / 2), animationDelay: `${-del}s` }}>
              {Array.from({ length: 14 }, (_, r) => (
                <g key={r} transform={`rotate(${Math.round(r * 360 / 14)})`}>
                  <line x1="0" y1="-22" x2="0" y2="-88" stroke={color} strokeWidth="4" strokeLinecap="round" />
                  <circle cx="0" cy="-96" r="4" fill={color} />
                </g>
              ))}
            </svg>
          </div>
        );
      })}
      {tipo === "patria" && <>
        <div style={{ position: "absolute", left: 34, top: 150, width: 4, height: 240, borderRadius: 2, background: "rgba(192,198,208,0.45)" }} />
        <div style={{ position: "absolute", left: 38, top: 158, display: "flex", opacity: 0.8 }}>
          {Array.from({ length: 16 }, (_, i) => (
            <div key={i} className="f-onda" style={{ width: 17, display: "flex", flexDirection: "column", animationDelay: `${(-i * 0.13).toFixed(2)}s` }}>
              <div style={{ height: 54, background: "#75aadb" }} />
              <div style={{ height: 54, background: "#eef1f6" }} />
              <div style={{ height: 54, background: "#75aadb" }} />
            </div>
          ))}
        </div>
        <Papelitos colores={["#75aadb", "#eef1f6"]} azar={azar} />
      </>}
      {tipo === "carnaval" && <Papelitos colores={pal} azar={azar} cantidad={22} />}
      {tipo !== "patria" && tipo !== "carnaval" && <Chispas pal={pal} azar={azar} cantidad={tipo === "otro" ? 14 : 10} />}
    </div>
  );
}
