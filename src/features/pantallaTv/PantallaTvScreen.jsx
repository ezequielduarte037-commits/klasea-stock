/* ═══════════════════════════════════════════════════════════════════════
   TV de Oficina Técnica · /tv/:token (sin login)
   Muestra Logística en una tele (Samsung de 32", 1366×768): los próximos
   5 días hábiles como foco; el día cargado y el río sólo cuando corresponden
   (reglas en logicaTv.js). Se dibuja a 1920×1080 y se escala a la pantalla.
   Los datos vienen de la función pantalla-tv (movimientos + SHN); el clima,
   de Open-Meteo, y los feriados, del calendario que ya usa RRHH.
   ?liviano=1 apaga las animaciones continuas si la tele no da.
   ═══════════════════════════════════════════════════════════════════════ */
import { useEffect, useMemo, useRef, useState } from "react";
import { useParams, useSearchParams } from "react-router-dom";
import { supabase } from "@/supabaseClient";
import { cargarFeriadosAnio } from "@/features/rrhh/feriados";
import { avisoCorto, avisoDelDia, diasDeLaSemana, iso, leerMovimiento, pleamarDelDia, rangoTexto, tipoClima, turnos } from "./logicaTv";
import { PlacaDia, PlacaRio, PlacaSemana } from "./PlacasTv";
import "./tv.css";

const CLIMA_URL = "https://api.open-meteo.com/v1/forecast?latitude=-34.44&longitude=-58.56&daily=weathercode,temperature_2m_max,temperature_2m_min,windspeed_10m_max,precipitation_probability_max&timezone=America%2FArgentina%2FBuenos_Aires&forecast_days=16";

function useEscala() {
  const [e, setE] = useState({ s: 1, x: 0, y: 0 });
  useEffect(() => {
    const medir = () => {
      const s = Math.min(window.innerWidth / 1920, window.innerHeight / 1080);
      setE({ s, x: (window.innerWidth - 1920 * s) / 2, y: (window.innerHeight - 1080 * s) / 2 });
    };
    medir();
    window.addEventListener("resize", medir);
    return () => window.removeEventListener("resize", medir);
  }, []);
  return e;
}

function useAhora(ms = 15000) {
  const [ahora, setAhora] = useState(() => new Date());
  useEffect(() => { const t = setInterval(() => setAhora(new Date()), ms); return () => clearInterval(t); }, [ms]);
  return ahora;
}

export default function PantallaTvScreen() {
  const { token } = useParams();
  const [params] = useSearchParams();
  const liviano = params.get("liviano") === "1";
  const escala = useEscala();
  const ahora = useAhora();
  const hoy = iso(ahora);
  const [datos, setDatos] = useState(null);
  const [error, setError] = useState("");
  const [clima, setClima] = useState({});
  const [feriados, setFeriados] = useState(new Map());

  // Datos de Logística y del río: cada 2 minutos. Si falla, queda lo último que llegó.
  useEffect(() => {
    let vivo = true;
    const leer = async () => {
      const { data, error: err } = await supabase.functions.invoke("pantalla-tv", { body: { token } });
      if (!vivo) return;
      if (err) {
        const estado = err?.context?.status;
        if (estado === 401) setError("Este link de la TV no es válido.");
        return;
      }
      setError("");
      setDatos(data);
    };
    leer();
    const t = setInterval(leer, 120_000);
    return () => { vivo = false; clearInterval(t); };
  }, [token]);

  // Clima: cada 30 minutos.
  useEffect(() => {
    let vivo = true;
    const leer = () => fetch(CLIMA_URL).then((r) => r.json()).then((p) => {
      if (!vivo || !p?.daily?.time) return;
      const sig = {};
      p.daily.time.forEach((f, i) => {
        sig[f] = {
          tipo: tipoClima(p.daily.weathercode[i]),
          max: Math.round(p.daily.temperature_2m_max[i]), min: Math.round(p.daily.temperature_2m_min[i]),
          lluvia: Math.round(p.daily.precipitation_probability_max[i] ?? 0), viento: p.daily.windspeed_10m_max[i] ?? 0,
        };
      });
      setClima(sig);
    }).catch(() => {});
    leer();
    const t = setInterval(leer, 30 * 60_000);
    return () => { vivo = false; clearInterval(t); };
  }, []);

  // Feriados del año (y del siguiente, para fin de año).
  const anio = Number(hoy.slice(0, 4));
  useEffect(() => {
    let vivo = true;
    Promise.all([anio, anio + 1].map((a) => cargarFeriadosAnio(a).catch(() => []))).then((listas) => {
      if (vivo) setFeriados(new Map(listas.flat().map((f) => [f.fecha, f])));
    });
    return () => { vivo = false; };
  }, [anio]);

  // Recarga la página una vez por día de madrugada, para tomar versiones nuevas.
  useEffect(() => {
    const t = setInterval(() => { const d = new Date(); if (d.getHours() === 5 && d.getMinutes() < 2) window.location.reload(); }, 60_000);
    return () => clearInterval(t);
  }, []);

  const vista = useMemo(() => {
    const todos = datos?.movimientos || [];
    const movsPorDia = {};
    for (const m of todos) (movsPorDia[m.fecha] ||= []).push(leerMovimiento(m, todos));
    const dias = diasDeLaSemana(hoy, feriados).map((d) => {
      const movs = movsPorDia[d.fecha] || [];
      const c = clima[d.fecha] || null;
      const plea = pleamarDelDia(datos?.rio, d.fecha);
      const sinAviso = d.feriado && !movs.length;
      return { ...d, movs, clima: c, plea, aviso: sinAviso ? "" : avisoDelDia({ movs, clima: c, plea }), avisoCorto: sinAviso ? "" : avisoCorto({ movs, clima: c, plea }) };
    });
    return { dias, movsPorDia, vuelta: turnos({ dias, movsPorDia, rio: datos?.rio }) };
  }, [datos, clima, feriados, hoy]);

  // La vuelta: cada placa su tiempo; al cambiar se vuelve a montar (repite la entrada).
  const [paso, setPaso] = useState(0);
  const vueltaRef = useRef(vista.vuelta);
  vueltaRef.current = vista.vuelta;
  const i = paso % Math.max(1, vista.vuelta.length);
  const actual = vista.vuelta[i];
  useEffect(() => {
    if (vista.vuelta.length < 2) return undefined;
    const t = setTimeout(() => setPaso((p) => (p + 1) % Math.max(1, vueltaRef.current.length)), actual.s * 1000);
    return () => clearTimeout(t);
  }, [paso, actual?.s, vista.vuelta.length]);

  const reloj = `${String(ahora.getHours()).padStart(2, "0")}:${String(ahora.getMinutes()).padStart(2, "0")}`;
  const ahoraMin = ahora.getHours() * 60 + ahora.getMinutes();
  const siguiente = vista.vuelta[(i + 1) % vista.vuelta.length];
  const sigue = vista.vuelta.length > 1 ? `SIGUE · ${siguiente.nombre}` : "SE ACTUALIZA SOLA";
  const barra = vista.vuelta.length > 1 ? actual.s : 120;

  let placa;
  if (error) placa = <Mensaje texto={error} />;
  else if (!datos) placa = <Mensaje texto="Cargando Logística…" />;
  else if (actual.k === "dia") {
    const d = vista.dias.find((x) => x.fecha === actual.fecha) || vista.dias[0];
    placa = <PlacaDia d={d} reloj={reloj} ahoraMin={ahoraMin} sigue={sigue} barra={barra} rio={datos.rio} />;
  } else if (actual.k === "rio") {
    placa = <PlacaRio rio={datos.rio} dias={vista.dias} reloj={reloj} hoy={hoy} sigue={sigue} barra={barra} />;
  } else {
    placa = <PlacaSemana dias={vista.dias} reloj={reloj} rango={rangoTexto(vista.dias.map((d) => d.fecha))} sigue={sigue} barra={barra} />;
  }

  return (
    <div className="tvk-raiz">
      <div className={`tvk${liviano ? " liviano" : ""}`} style={{ transform: `translate(${escala.x}px, ${escala.y}px) scale(${escala.s})` }}>
        <div key={`${actual?.k}-${actual?.fecha || ""}-${paso}`}>{placa}</div>
      </div>
    </div>
  );
}

function Mensaje({ texto }) {
  return (
    <div style={{ width: 1920, height: 1080, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18, background: "#08090d" }}>
      <div style={{ fontSize: 22, letterSpacing: ".32em", color: "#969eac" }}>KLASE A · OFICINA TÉCNICA</div>
      <div style={{ fontSize: 44, fontWeight: 300 }}>{texto}</div>
    </div>
  );
}
