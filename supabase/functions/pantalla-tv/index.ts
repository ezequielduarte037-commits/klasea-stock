// Pantalla de la TV de Oficina Técnica (/tv/:token).
// La TV no inicia sesión: entra con un token fijo (secreto PANTALLA_TV_TOKEN) y
// esta función le devuelve sólo lo que muestra: los movimientos de Logística de
// las próximas dos semanas y el río en San Fernando (Hidrografía Naval).
// El SHN no deja leer su API desde el navegador (pide Referer de hidro.gob.ar),
// por eso se lee acá, con cache en memoria.
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-region, x-supabase-api-version",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
}

const UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36";
const SHN_HEADERS = { "User-Agent": UA, Referer: "https://www.hidro.gob.ar/", Origin: "https://www.hidro.gob.ar", Accept: "application/json" };

const cache = new Map<string, { at: number; valor: unknown }>();
async function conCache<T>(clave: string, minutos: number, leer: () => Promise<T>): Promise<T | null> {
  const previo = cache.get(clave);
  if (previo && Date.now() - previo.at < minutos * 60_000) return previo.valor as T;
  try {
    const valor = await leer();
    cache.set(clave, { at: Date.now(), valor });
    return valor;
  } catch (error) {
    console.error("pantalla-tv", clave, error);
    return previo ? previo.valor as T : null;
  }
}

async function shn(ruta: string) {
  const r = await fetch(`https://api.shn.gob.ar/${ruta}`, { headers: SHN_HEADERS, signal: AbortSignal.timeout(8000) });
  if (!r.ok) throw new Error(`SHN ${ruta}: ${r.status}`);
  return r.json();
}

// Tabla de mareas del mes (predicción astronómica). Devuelve los extremos con fecha.
async function tablaDelMes(anio: number, mes: number) {
  const r = await fetch("https://www.hidro.gob.ar/oceanografia/Tmareas/RE_TablasDeMarea.asp", {
    method: "POST",
    headers: { "User-Agent": UA, Referer: "https://www.hidro.gob.ar/oceanografia/Tmareas/Form_Tmareas.asp", "Content-Type": "application/x-www-form-urlencoded" },
    body: `FAnio=${anio}&Localidad=SANF&FMes=${mes}`,
    signal: AbortSignal.timeout(8000),
  });
  if (!r.ok) throw new Error(`Tabla de mareas: ${r.status}`);
  const texto = (await r.text()).replace(/<[^>]*>/g, " ").replace(/&nbsp;/g, " ").replace(/\s+/g, " ");
  const desde = texto.indexOf("DIA HORA:MIN ALTURA");
  if (desde < 0) throw new Error("Tabla de mareas sin datos");
  const extremos: { fecha: string; hora: string; altura: number }[] = [];
  const re = /(?:^|\s)(\d{2})((?:\s\d{2}:\d{2}\s\d,\d{2})+)/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(texto.slice(desde)))) {
    const fecha = `${anio}-${String(mes).padStart(2, "0")}-${m[1]}`;
    for (const p of m[2].matchAll(/(\d{2}:\d{2})\s(\d,\d{2})/g)) extremos.push({ fecha, hora: p[1], altura: Number(p[2].replace(",", ".")) });
  }
  if (extremos.length < 50) throw new Error("Tabla de mareas incompleta");
  return extremos;
}

function hoyArgentina() {
  return new Date(Date.now() - 3 * 3600_000).toISOString().slice(0, 10);
}
function sumarDias(fecha: string, n: number) {
  const d = new Date(`${fecha}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}

async function rio() {
  const hoy = hoyArgentina();
  const [anio, mes] = hoy.split("-").map(Number);
  const siguiente = mes === 12 ? [anio + 1, 1] : [anio, mes + 1];
  const [alturas, tendencias, emisiones, pronostico, tabla1, tabla2] = await Promise.all([
    conCache("alturas", 10, () => shn("altura-mareas/")),
    conCache("tendencias", 10, () => shn("altura-mareas/tendencias")),
    conCache("emisiones", 10, () => shn("altura-mareas/emisiones")),
    conCache("pronostico", 30, () => shn("pronostico-mareologico/ultimo")),
    conCache(`tabla-${anio}-${mes}`, 720, () => tablaDelMes(anio, mes)),
    conCache(`tabla-${siguiente[0]}-${siguiente[1]}`, 720, () => tablaDelMes(siguiente[0], siguiente[1])),
  ]);

  // Serie de San Fernando: medida y tabla, cada 15 min (24 h atrás, 12 h adelante).
  // deno-lint-ignore no-explicit-any
  const serie = ((alturas as any)?.data || []).map((x: any) => {
    // deno-lint-ignore no-explicit-any
    const v = (x.valores || []).find((y: any) => y?.estacion?.codigo === "SFER");
    return v ? { t: x.intervalo, medida: v.altura, tabla: v.prediccion } : null;
  }).filter(Boolean).sort((a: { t: string }, b: { t: string }) => a.t.localeCompare(b.t));

  // deno-lint-ignore no-explicit-any
  const sf = ((tendencias as any)?.data || []).find((x: any) => x.estacion === "San Fernando") || null;
  // deno-lint-ignore no-explicit-any
  const zonas = (pronostico as any)?.zonas || [];
  // deno-lint-ignore no-explicit-any
  const interior = zonas.find((z: any) => /interior/i.test(z.zona)) || null;
  // deno-lint-ignore no-explicit-any
  const puerto = interior?.puertos?.find((p: any) => p.puerto === "San Fernando") || null;

  // Pleamares por día: un extremo es pleamar si es más alto que sus vecinos.
  const extremos = [...((tabla1 as unknown[]) || []), ...((tabla2 as unknown[]) || [])] as { fecha: string; hora: string; altura: number }[];
  const pleamares: Record<string, { hora: string; altura: number }[]> = {};
  extremos.forEach((e, i) => {
    const antes = extremos[i - 1]?.altura ?? -Infinity;
    const despues = extremos[i + 1]?.altura ?? -Infinity;
    if (e.altura > antes && e.altura > despues) (pleamares[e.fecha] ||= []).push({ hora: e.hora, altura: e.altura });
  });
  const desde = sumarDias(hoy, -1), hasta = sumarDias(hoy, 16);
  const pleamaresRango = Object.fromEntries(Object.entries(pleamares).filter(([f]) => f >= desde && f <= hasta));

  return {
    actual: sf?.ultima ? { altura: sf.ultima.altura, tabla: sf.ultima.prediccion, hora: sf.ultima.fecha_hora } : null,
    tendencia: sf?.tendencia ? { direccion: sf.tendencia.direccion, tasa: sf.tendencia.tasa_m_h } : null,
    // deno-lint-ignore no-explicit-any
    avisos: ((emisiones as any)?.data || []).map((e: any) => ({ tipo: e.tipo ?? e.tipoEmision ?? null, texto: e.texto ?? e.descripcion ?? e.titulo ?? JSON.stringify(e).slice(0, 240) })),
    pronostico: puerto ? {
      fecha: (pronostico as { fecha?: string })?.fecha ?? null,
      correccion: interior?.correccion ?? null,
      perspectiva: interior?.perspectiva ?? null,
      // deno-lint-ignore no-explicit-any
      extremos: (puerto.valores || []).map((v: any) => ({ tipo: v.extremo, fecha: v.fecha, hora: v.hora, altura: Number(v.altura) })),
    } : null,
    serie,
    pleamares: pleamaresRango,
  };
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const esperado = Deno.env.get("PANTALLA_TV_TOKEN") ?? "";
    const { token } = await req.json().catch(() => ({}));
    if (!esperado || typeof token !== "string" || token !== esperado) return json({ error: "Link no válido" }, 401);

    const admin = createClient(Deno.env.get("SUPABASE_URL") ?? "", Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "");
    const hoy = hoyArgentina();
    const movimientos = await conCache(`movs-${hoy}`, 1, async () => {
      const { data, error } = await admin
        .from("calendario_eventos")
        .select("id,fecha,hora,estado,titulo,carga,obra,modalidad,prioridad,transportes,paradas,tipo_transporte,proveedor_logistico,union_estado,viaje_sugerido_id,viaje_grupo_id")
        .eq("clase", "solicitud_logistica")
        .gte("fecha", hoy)
        .lte("fecha", sumarDias(hoy, 16))
        .neq("estado", "cancelado")
        .order("fecha", { ascending: true })
        .order("hora", { ascending: true });
      if (error) throw error;
      // Sólo el nombre de cada lugar: nada de direcciones ni teléfonos en la TV.
      return (data || []).map((m) => ({
        ...m,
        // deno-lint-ignore no-explicit-any
        paradas: Array.isArray(m.paradas) ? m.paradas.map((p: any) => ({ tipo: p?.tipo ?? null, lugar: p?.lugar ?? "" })) : [],
      }));
    });
    const datosRio = await rio().catch((error) => { console.error("pantalla-tv rio", error); return null; });
    return json({ hoy, ahora: new Date().toISOString(), movimientos: movimientos ?? [], rio: datosRio });
  } catch (error) {
    console.error("pantalla-tv", error);
    return json({ error: "No se pudieron leer los datos" }, 500);
  }
});
