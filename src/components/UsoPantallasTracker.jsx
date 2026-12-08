import { useEffect, useRef } from "react";
import { useLocation } from "react-router-dom";
import { supabase } from "@/supabaseClient";
import { normalizarRuta, tabDeBusqueda } from "@/lib/usoPantallas";

// Anota qué pantalla abre cada persona y cuánto tiempo la tiene a la vista
// (tabla uso_pantallas). No muestra nada ni frena nada: si falla, se pierde ese
// dato y listo.
const ENVIO_CADA_MS = 5 * 60 * 1000;

function enviar(ruta, tab, visita, segundos) {
  if (!ruta || (!visita && !(segundos > 0))) return;
  supabase
    .rpc("registrar_uso_pantalla", { p_ruta: ruta, p_tab: tab, p_visita: visita, p_segundos: Math.round(segundos) })
    .then(() => null, () => null);
}

export default function UsoPantallasTracker() {
  const location = useLocation();
  const actual = useRef({ ruta: "", tab: "", desde: 0 });

  // Cierra el tramo a la vista de la pantalla actual y lo manda.
  const cerrarTramo = () => {
    const a = actual.current;
    if (!a.ruta || !a.desde) return;
    const segundos = (Date.now() - a.desde) / 1000;
    a.desde = document.visibilityState === "visible" ? Date.now() : 0;
    if (segundos >= 1) enviar(a.ruta, a.tab, false, segundos);
  };

  const ruta = normalizarRuta(location.pathname);
  const tab = tabDeBusqueda(location.search);

  useEffect(() => {
    const a = actual.current;
    if (a.ruta === ruta && a.tab === tab) return;
    cerrarTramo();
    actual.current = { ruta, tab, desde: document.visibilityState === "visible" ? Date.now() : 0 };
    enviar(ruta, tab, true, 0);
  }, [ruta, tab]);

  useEffect(() => {
    const alCambiarVisibilidad = () => {
      if (document.visibilityState === "visible") {
        if (!actual.current.desde) actual.current.desde = Date.now();
      } else {
        cerrarTramo();
        actual.current.desde = 0;
      }
    };
    const timer = window.setInterval(cerrarTramo, ENVIO_CADA_MS);
    document.addEventListener("visibilitychange", alCambiarVisibilidad);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", alCambiarVisibilidad);
      cerrarTramo();
    };
  }, []);

  return null;
}
