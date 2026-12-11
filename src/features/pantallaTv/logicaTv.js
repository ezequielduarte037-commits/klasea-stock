// Lógica de la TV de Oficina Técnica: qué días van, cómo se lee cada movimiento
// y qué placas entran en la vuelta. Sin React, para poder probarla sola.

// Umbrales (se ajustan acá).
// Desde cuántos movimientos un día tiene placa propia. Va de la mano con la semana,
// que en cada fila muestra 2 tarjetas: desde 3, el resto se ve en la placa del día.
export const MOVIMIENTOS_DIA_CARGADO = 3;
// Pleamar «alta» para el astillero. La tabla de San Fernando tiene pleamar media 1,19 m
// y máxima 1,74 m: con 1,40 entraba casi todos los días, por eso arranca en 1,60.
export const PLEAMAR_ALTA = 1.6;
export const SEGUNDOS = { semana: 60, dia: 25, rio: 20 };

export const TRANSPORTE = {
  grua: { label: "Grúa", plural: "Grúas", dibujo: "grua", color: "#67e8f9" },
  hidrogrua: { label: "Hidrogrúa", plural: "Hidrogrúas", dibujo: "hidrogrua", color: "#5eead4" },
  camion: { label: "Camión", plural: "Camiones", dibujo: "camion", color: "#a78bfa" },
  flete: { label: "Flete", plural: "Fletes", dibujo: "flete", color: "#7eb3ff" },
  motomensajeria: { label: "Moto", plural: "Motos", dibujo: "moto", color: "#fb923c" },
  otro: { label: "Otro", plural: "Otros", dibujo: "flete", color: "#969eac" },
};

export const ESTADO = {
  solicitado: { corto: "Pendiente", color: "#7eb3ff" },
  fecha_propuesta: { corto: "A confirmar", color: "#a78bfa" },
  fecha_aceptada: { corto: "Aceptada", color: "#67e8f9" },
  confirmado: { corto: "Confirmado", color: "#34d399" },
  realizado: { corto: "Realizado", color: "#5eead4" },
};

const DIAS = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
const DIAS_LARGOS = ["DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"];
const DIAS_NOMBRE = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
const MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];

export const iso = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
export const desdeIso = (f) => { const [a, m, d] = f.split("-").map(Number); return new Date(a, m - 1, d, 12); };
export const sumarDias = (f, n) => { const d = desdeIso(f); d.setDate(d.getDate() + n); return iso(d); };
export const metros = (n) => (n == null || Number.isNaN(Number(n)) ? "—" : Number(n).toFixed(2).replace(".", ","));

export function fechaLarga(f) {
  const d = desdeIso(f);
  return `${DIAS_NOMBRE[d.getDay()]} ${d.getDate()} de ${MESES[d.getMonth()]}`;
}

export function rangoTexto(fechas) {
  if (!fechas.length) return "";
  const a = desdeIso(fechas[0]), b = desdeIso(fechas[fechas.length - 1]);
  if (a.getMonth() === b.getMonth()) return `${a.getDate()} al ${b.getDate()} de ${MESES[b.getMonth()]}`;
  return `${a.getDate()} de ${MESES[a.getMonth()]} al ${b.getDate()} de ${MESES[b.getMonth()]}`;
}

// Para la ficha del encabezado: «16 DIC» y «11 — 17 DIC» (o «29 DIC — 2 ENE»).
const mesCorto = (d) => MESES[d.getMonth()].slice(0, 3).toUpperCase();
export function fechaCorta(f) {
  const d = desdeIso(f);
  return `${d.getDate()} ${mesCorto(d)}`;
}
export function rangoCorto(fechas) {
  if (!fechas.length) return "";
  const a = desdeIso(fechas[0]), b = desdeIso(fechas[fechas.length - 1]);
  if (a.getMonth() === b.getMonth()) return `${a.getDate()} — ${b.getDate()} ${mesCorto(b)}`;
  return `${a.getDate()} ${mesCorto(a)} — ${b.getDate()} ${mesCorto(b)}`;
}

// Letra que se lee sobre el cielo pintado de cada día: oscura en los claros, blanca en los grises.
export const tintaCielo = (tipo) => (tipo === "sol" || tipo === "nublado" ? "#0b2036" : "#ffffff");

export const COLOR_FERIADO = { navidad: "#34d399", anio: "#a78bfa", patria: "#75aadb", carnaval: "#f472b6", otro: "#7eb3ff" };

// Animación según el feriado.
export function animacionFeriado(fecha, nombre = "") {
  const md = fecha.slice(5);
  if (md === "12-25" || /navidad/i.test(nombre)) return "navidad";
  if (md === "01-01" || /año nuevo/i.test(nombre)) return "anio";
  if (/carnaval/i.test(nombre)) return "carnaval";
  if (["05-25", "07-09", "06-20", "08-17", "04-02", "06-17", "06-15", "11-20", "11-23"].includes(md) || /independencia|revoluci|belgrano|san mart|güemes|malvinas|soberan/i.test(nombre)) return "patria";
  return "otro";
}

// Hoy (si es día de semana) y los días hábiles que siguen hasta juntar 5.
// Sábado y domingo no cuentan; un feriado entre semana va marcado.
export function diasDeLaSemana(hoy, feriados = new Map(), cantidad = 5) {
  const dias = [];
  let f = hoy;
  for (let i = 0; dias.length < cantidad && i < 21; i++, f = sumarDias(f, 1)) {
    const dow = desdeIso(f).getDay();
    if (dow === 0 || dow === 6) continue;
    const fer = feriados.get(f) || null;
    dias.push({
      fecha: f, dow, esHoy: f === hoy,
      corto: DIAS[dow], num: desdeIso(f).getDate(), largo: DIAS_LARGOS[dow],
      feriado: fer && fer.tipo === "feriado" ? { nombre: fer.nombre, animacion: animacionFeriado(f, fer.nombre) } : null,
      noLaborable: fer && fer.tipo !== "feriado" ? fer.nombre : null,
    });
  }
  return dias;
}

const sinGalpon = (s = "") => String(s).replace(/^Galp[oó]n\s+/i, "").trim();

function textoTransporte(t) {
  const info = TRANSPORTE[t?.tipo] || TRANSPORTE.otro;
  const cant = Number(t?.cantidad) || 1;
  let prov = String(t?.proveedor || "").trim();
  // «Grúas Delta», «Hidrogrúas Flor»: el proveedor ya dice qué es.
  const yaDice = new RegExp(`^(${info.label}|${info.plural})\\s+`, "i");
  if (yaDice.test(prov)) prov = prov.replace(yaDice, "");
  return `${cant > 1 ? `${cant} ` : ""}${cant > 1 ? info.plural : info.label}${prov ? ` ${prov}` : ""}`;
}

// Un movimiento de calendario_eventos, listo para la TV.
export function leerMovimiento(m, todos = []) {
  const transportes = Array.isArray(m.transportes) && m.transportes.length
    ? m.transportes
    : [{ tipo: m.tipo_transporte || "otro", cantidad: 1, proveedor: m.proveedor_logistico || "" }];
  const principal = TRANSPORTE[transportes[0]?.tipo] || TRANSPORTE.otro;
  const paradas = Array.isArray(m.paradas) ? m.paradas : [];
  const origen = paradas.find((p) => p.tipo === "origen")?.lugar;
  const destino = paradas.find((p) => p.tipo === "destino")?.lugar;
  const lugares = paradas.map((p) => p.lugar).filter(Boolean);
  const ruta = origen && destino && origen !== destino ? `${sinGalpon(origen)} → ${sinGalpon(destino)}`
    : lugares.length ? `En ${lugares[0]}` : "";
  const hora = m.hora ? String(m.hora).slice(0, 5) : "";
  const min = hora ? Number(hora.slice(0, 2)) * 60 + Number(hora.slice(3, 5)) : null;
  let union = "";
  if (m.union_estado === "sugerida" && m.viaje_sugerido_id) {
    const otro = todos.find((x) => x.id === m.viaje_sugerido_id);
    if (otro) union = `¿Va junto con ${otro.obra || otro.titulo || "el otro"}?`;
  }
  const est = ESTADO[m.estado] || ESTADO.solicitado;
  const conGrua = transportes.some((t) => t.tipo === "grua" || t.tipo === "hidrogrua");
  return {
    id: m.id, fecha: m.fecha, hora: hora || "—", min,
    titulo: m.titulo || m.carga || "Movimiento", obra: m.obra || "",
    dibujo: principal.dibujo, color: principal.color,
    vehiculos: transportes.map((t) => (TRANSPORTE[t.tipo] || TRANSPORTE.otro).dibujo),
    recursos: transportes.map(textoTransporte).join(" + "), ruta,
    estado: est.corto, estadoColor: est.color, realizado: m.estado === "realizado",
    union, conGrua,
  };
}

// Pleamar más alta del día según la tabla (y el pronóstico del SHN para hoy).
export function pleamarDelDia(rio, fecha) {
  const lista = [...(rio?.pleamares?.[fecha] || [])];
  const pron = rio?.pronostico?.extremos || [];
  for (const e of pron) {
    if (e.tipo !== "PLEAMAR" || !e.fecha) continue;
    const [d, mm, a] = e.fecha.split("/");
    if (`${a}-${mm}-${d}` === fecha) lista.push({ hora: e.hora, altura: e.altura, pronostico: true });
  }
  if (!lista.length) return null;
  // El pronóstico corrige la tabla: si hay, manda.
  const conPron = lista.filter((x) => x.pronostico);
  const base = conPron.length ? conPron : lista;
  return base.reduce((a, b) => (b.altura > a.altura ? b : a));
}

// Clima de Open-Meteo → tipo de dibujo.
export function tipoClima(codigo) {
  const c = Number(codigo);
  if (c >= 95) return "tormenta";
  if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "lluvia";
  if (c <= 1) return "sol";
  return "nublado";
}

export function avisoDelDia({ movs, clima, plea }) {
  if (plea && plea.altura >= PLEAMAR_ALTA) return `Pleamar alta: ${metros(plea.altura)} m a las ${plea.hora}.`;
  const grua = movs.filter((m) => m.conGrua && !m.realizado).length;
  if (grua && clima) {
    const trabajos = grua === 1 ? "Un trabajo" : `${grua} trabajos`;
    if (clima.tipo === "tormenta") return `${trabajos} con grúa y tormenta anunciada.`;
    if (clima.lluvia >= 60) return `${trabajos} con grúa y ${clima.lluvia} % de lluvia anunciada.`;
    if (clima.viento >= 35) return `Viento de ${Math.round(clima.viento)} km/h con ${grua === 1 ? "un trabajo" : `${grua} trabajos`} de grúa.`;
  }
  return "";
}

// Lo mismo en pocas palabras, para la fila de la semana (se lee de lejos).
export function avisoCorto({ movs, clima, plea }) {
  if (plea && plea.altura >= PLEAMAR_ALTA) return "Pleamar alta";
  const grua = movs.some((m) => m.conGrua && !m.realizado);
  if (!grua || !clima) return "";
  if (clima.tipo === "tormenta") return "Grúa con tormenta";
  if (clima.lluvia >= 60) return "Grúa con lluvia";
  if (clima.viento >= 35) return "Grúa con viento";
  return "";
}

export function rioAlto(rio, dias) {
  if (!rio) return false;
  if ((rio.avisos || []).length) return true;
  if (rio.actual?.altura >= PLEAMAR_ALTA) return true;
  // «UN METRO SOBRE los valores de la tabla» (CENTIMETROS no cuenta).
  if (/\bMETROS?\b/i.test(rio.pronostico?.correccion || "") && /SOBRE/i.test(rio.pronostico?.correccion || "")) return true;
  return dias.some((d) => (pleamarDelDia(rio, d.fecha)?.altura ?? 0) >= PLEAMAR_ALTA);
}

// Qué placas entran en la vuelta y cuánto dura cada una.
export function turnos({ dias, movsPorDia, rio }) {
  const t = [{ k: "semana", s: SEGUNDOS.semana, nombre: "PRÓXIMOS 5 DÍAS" }];
  for (const d of dias) {
    if ((movsPorDia[d.fecha] || []).length >= MOVIMIENTOS_DIA_CARGADO && t.filter((x) => x.k === "dia").length < 3) {
      t.push({ k: "dia", fecha: d.fecha, s: SEGUNDOS.dia, nombre: d.esHoy ? "HOY" : `${d.largo} ${d.num}` });
    }
  }
  if (rioAlto(rio, dias)) t.push({ k: "rio", s: SEGUNDOS.rio, nombre: "EL RÍO" });
  return t;
}

// ── El río en palabras ─────────────────────────────────────────────────────────
const NUMEROS = { UN: 1, UNO: 1, DOS: 2, TRES: 3, CUATRO: 4, CINCO: 5, SEIS: 6, SIETE: 7, OCHO: 8, NUEVE: 9, DIEZ: 10, QUINCE: 15, VEINTE: 20, VEINTICINCO: 25, TREINTA: 30, CUARENTA: 40, CINCUENTA: 50, SESENTA: 60, SETENTA: 70, OCHENTA: 80, NOVENTA: 90 };
const sinTildes = (s) => String(s || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toUpperCase();

// La corrección del SHN («UN METRO SOBRE LOS VALORES INDICADOS EN LAS TABLAS DE MAREA,
// LUEGO DISMINUYENDO…») dicha como la diría alguien de la oficina. "" si no se entiende.
export function correccionEnPalabras(texto) {
  const t = sinTildes(texto);
  const m = t.match(/\b([A-Z]+|\d+(?:[.,]\d+)?)\s+(METROS?|CENTIMETROS?)\s+(SOBRE|BAJO|DEBAJO)\b/);
  if (!m) return "";
  const n = NUMEROS[m[1]] ?? Number(m[1].replace(",", "."));
  if (!n) return "";
  const cuanto = /^METRO/.test(m[2]) ? `${String(n).replace(".", ",")} m` : `${n} cm`;
  const sentido = m[3] === "SOBRE" ? "más alto" : "más bajo";
  const despues = /DISMINUYENDO|DESCENDIENDO|COINCIDIR/.test(t) ? " y después vuelve a lo normal" : "";
  return `El SHN anuncia el río hasta ${cuanto} ${sentido} que la tabla de mareas${despues}.`;
}

// Lo que viene: bajamares y pleamares del pronóstico del SHN que todavía no pasaron;
// si el pronóstico ya no tiene, las pleamares de la tabla. Con minutos que faltan.
export function proximosExtremos(rio, ahora = new Date(), cantidad = 2) {
  const desdeDMY = (f, h) => { const [d, m, a] = String(f).split("/"); return new Date(`${a}-${m}-${d}T${h}:00`); };
  const lista = (rio?.pronostico?.extremos || []).map((e) => ({ tipo: e.tipo === "BAJAMAR" ? "bajamar" : "pleamar", hora: e.hora, altura: e.altura, cuando: desdeDMY(e.fecha, e.hora), fuente: "pronostico" }));
  for (const [f, ps] of Object.entries(rio?.pleamares || {}).sort(([a], [b]) => a.localeCompare(b))) {
    for (const p of ps) lista.push({ tipo: "pleamar", hora: p.hora, altura: p.altura, cuando: new Date(`${f}T${p.hora}:00`), fuente: "tabla" });
  }
  const futuros = lista.filter((e) => !Number.isNaN(e.cuando.getTime()) && e.cuando > ahora).sort((a, b) => a.cuando - b.cuando);
  // Si hay pronóstico para un horario, la tabla de esa misma marea (±3 h) sobra.
  const sinRepetir = futuros.filter((e) => e.fuente === "pronostico" || !futuros.some((o) => o.fuente === "pronostico" && o.tipo === e.tipo && Math.abs(o.cuando - e.cuando) < 3 * 3600_000));
  return sinRepetir.slice(0, cantidad).map((e) => ({ ...e, faltan: Math.round((e.cuando - ahora) / 60_000) }));
}

export function faltaTexto(min) {
  if (min < 60) return `en ${min} min`;
  const h = Math.floor(min / 60), m = min % 60;
  return m ? `en ${h} h ${String(m).padStart(2, "0")} min` : `en ${h} h`;
}
