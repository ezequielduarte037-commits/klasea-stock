import { PLANTILLAS, solicitudPayload } from "./solicitudLogistica.js";

export const hoyArgentina = (now = new Date()) =>
  new Intl.DateTimeFormat("sv-SE", { timeZone: "America/Argentina/Buenos_Aires" }).format(now);

const tipos = ["flete", "camion", "hidrogrua", "grua", "motomensajeria", "otro"];
const etiquetas: Record<string, string> = { camion: "camión", grua: "grúa", hidrogrua: "hidrogrúa", motomensajeria: "motomensajería" };
const clean = (value: unknown) => typeof value === "string" ? value.trim() : "";
const question = (message: string) => ({ kind: "question" as const, message });

export const instruccionesLogistica = `Si pide coordinar flete, retiro, traslado, desmolde o izaje, usá intent="logistica".
Las reglas de compras (ítems, cantidades de materiales, obra obligatoria) son solo para compras.
Para movimientos devolvé {"kind":"draft","draft":{"intent":"logistica","movimiento":{
"plantillaCodigo":null,"modalidad":"traslado","carga":"","obra":"","fechaSolicitada":"YYYY-MM-DD","horaSolicitada":"",
"transportes":[{"tipo":"flete","cantidad":1}],"paradas":[{"lugar":"","direccion":"","recibe":"","telefono":""}],
"observaciones":"","urgente":false,"urgenteMotivo":""}}}.
Tipos: ${tipos.join(", ")}. Plantillas del calendario: ${JSON.stringify(PLANTILLAS)}.
Usá desmolde para un desmolde, traslado_techo para mover un techo y trabajo_en_sitio para un izaje sin traslado. Omití los campos de la plantilla que no se modifican.
Conservá todos los cambios explícitos, las paradas intermedias y su orden. Para trabajo_en_sitio basta un lugar.
Obra, hora, dirección, contacto y notas son opcionales. No inventes datos. Resolvé fechas relativas en Buenos Aires.
Si falta un dato obligatorio preguntá solo por ese dato, teniendo en cuenta la plantilla y el historial.
Al corregir un borrador de logística devolvé el movimiento completo con los demás campos conservados.`;

export function solicitaLogistica(text: string) {
  const plain = text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  const recurso = "(?:flete|traslado|camion|hidrogrua|grua|desmolde|izaje|motomensajeria)";
  return new RegExp("\\b(?:solicitar|solicito|pedir|pedime|necesito|coordinar|coordiname|mandame|reservar|pedido de)\\s+(?:(?:un|una|el|la|dos|\\d+)\\s+)?" + recurso + "\\b").test(plain)
    || /\b(?:movimiento|pedido de flete)\s+(?:de|en)\s+logistica\b/.test(plain);
}

export function puedeSolicitar(profile: {role?: string; is_admin?: boolean}) {
  return profile.is_admin === true || ["admin", "tecnica", "administracion"].includes(profile.role || "");
}

export function prepararMovimiento(raw: any, now = new Date()) {
  const m = raw || {};
  const template = PLANTILLAS.find(t => t.codigo === m.plantillaCodigo);
  const modalidad = clean(m.modalidad) || template?.modalidad || "traslado";
  const onsite = modalidad === "trabajo_en_sitio";
  const carga = clean(m.carga) || template?.carga || "";
  if (!carga) return question("¿Qué necesitás trasladar o qué trabajo hay que hacer?");
  const fecha = clean(m.fechaSolicitada);
  const date = new Date(fecha + "T12:00:00Z");
  if (!/^\d{4}-\d{2}-\d{2}$/.test(fecha) || !Number.isFinite(+date) || date.toISOString().slice(0, 10) !== fecha || fecha < hoyArgentina(now))
    return question("¿Para qué fecha necesitás el movimiento?");
  const hora = clean(m.horaSolicitada);
  if (hora && !/^([01]\d|2[0-3]):[0-5]\d$/.test(hora)) return question("¿A qué hora lo necesitás?");
  const resources = m.transportes ?? template?.transportes;
  if (!Array.isArray(resources) || !resources.length || resources.some(r => !tipos.includes(r?.tipo) || !Number.isSafeInteger(r.cantidad) || r.cantidad < 1))
    return question("¿Qué transporte necesitás y cuántas unidades?");
  const transportes = resources.map(r => ({ tipo: r.tipo, cantidad: r.cantidad, proveedor: clean(r.proveedor) }));
  const stops = m.paradas ?? template?.paradas;
  if (!Array.isArray(stops) || (onsite ? stops.length !== 1 : stops.length < 2) || stops.some(s => !clean(s?.lugar) && !clean(s?.direccion)))
    return question(onsite ? "¿Dónde se hace el trabajo?" : "¿Dónde se retira la carga y dónde se entrega?");
  const paradas = stops.map((s, i) => ({
    tipo: onsite ? "lugar" : i === 0 ? "origen" : i === stops.length - 1 ? "destino" : "parada",
    lugar: clean(s.lugar), direccion: clean(s.direccion), recibe: clean(s.recibe), telefono: clean(s.telefono),
  }));
  const pronto = Date.parse(fecha + "T" + (hora || "23:59") + ":00-03:00") - +now < 48 * 3600000;
  const form = {
    modalidad: onsite ? "trabajo_en_sitio" : "traslado", plantillaCodigo: template?.codigo || "", carga,
    transportes, paradas, obra: clean(m.obra), fechaSolicitada: fecha, horaSolicitada: hora,
    urgente: m.urgente === true, urgenteMotivo: clean(m.urgenteMotivo), observaciones: clean(m.observaciones),
  };
  const message = [
    "*Solicitud de Logística*", carga + (form.obra ? " · " + form.obra : ""),
    fecha.split("-").reverse().join("/") + (hora ? " a las " + hora : " · sin horario"),
    transportes.map(r => r.cantidad + " × " + (etiquetas[r.tipo] || r.tipo) + (r.proveedor ? " (" + r.proveedor + ")" : "")).join(" + "),
    paradas.map(s => [s.lugar, s.direccion, s.recibe, s.telefono].filter(Boolean).join(", ")).join(" → "),
    (form.urgente || pronto) ? "Urgente" + (form.urgenteMotivo ? " · " + form.urgenteMotivo : "") : "",
    form.observaciones,
  ].filter(Boolean).join("\n");
  return { kind: "draft" as const, message, form, payload: (profile: {id: string}) => solicitudPayload({ ...form, urgente: form.urgente || pronto }, profile) };
}

export function respuestaMovimiento(raw: unknown) {
  const result = prepararMovimiento(raw);
  if (result.kind === "question") return result;
  return { kind: "draft" as const, message: result.message, draft: {
    intent: "logistica" as const, movimiento: result.form, title: result.form.carga, description: "",
    priority: "media" as const, items: [], project_code: result.form.obra || null,
  } };
}
