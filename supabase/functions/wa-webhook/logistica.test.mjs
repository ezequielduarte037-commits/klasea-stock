import test from "node:test";
import assert from "node:assert/strict";
import { registerHooks } from "node:module";
import { prepararMovimiento, hoyArgentina } from "../_shared/waLogistica.ts";

const fecha = "2099-02-12";
const solicitante = { id: "tecnico", role: "tecnica", username: "Técnica" };
const coordinador = { id: "coord", role: "compras" };

test("plantillas del calendario, huso argentino y urgencia de 48 horas", () => {
  const ahora = new Date("2026-12-05T01:00:00Z");
  assert.equal(hoyArgentina(ahora), "2026-12-04");
  for (const [codigo, recursos] of [["desmolde", ["grua", "camion"]], ["traslado_techo", ["hidrogrua"]]]) {
    const result = prepararMovimiento({ plantillaCodigo: codigo, fechaSolicitada: "2026-12-05" }, ahora);
    const row = result.payload(solicitante);
    assert.deepEqual(row.transportes.map(r => r.tipo), recursos);
    assert.equal(row.transportes[0].cantidad, codigo === "desmolde" ? 2 : 1);
    assert.deepEqual(row.paradas.map(s => s.lugar), ["Galpón Pampa", "Galpón Chubut"]);
    assert.equal(row.prioridad, "urgente");
    assert.equal(row.hora, null);
  }
});

test("trabajo en sitio, paradas intermedias, datos faltantes y fechas inválidas", () => {
  const base = { plantillaCodigo: "trabajo_en_sitio", fechaSolicitada: fecha };
  assert.equal(prepararMovimiento(base).kind, "question");
  const onsite = prepararMovimiento({ ...base, paradas: [{ lugar: "Chubut" }] });
  assert.equal(onsite.form.paradas[0].tipo, "lugar");
  const traslado = { ...base, plantillaCodigo: "desmolde", paradas: [{ lugar: "Gallus" }, { lugar: "Barón" }, { lugar: "Chubut" }] };
  assert.deepEqual(prepararMovimiento(traslado).form.paradas.map(s => s.tipo), ["origen", "parada", "destino"]);
  for (const cambio of [{ fechaSolicitada: "2099-02-30" }, { fechaSolicitada: "2000-01-01" }, { horaSolicitada: "25:00" }, { paradas: [{}] }, { transportes: [{ tipo: "grua", cantidad: -1 }] }]) {
    assert.equal(prepararMovimiento({ ...traslado, ...cambio }).kind, "question");
  }
});

// Procesa los webhooks reales, sustituyendo únicamente servicios externos y almacenamiento.
function baseSimulada() {
  const tablas = {
    user_phones: [{ phone: "123", user_id: solicitante.id, verified_at: "hoy", profiles: { ...solicitante } }],
    profiles: [coordinador], calendario_eventos: [], bot_conversations: [], produccion_obras: [],
  };
  const db = { auth: { getUser: async () => ({ data: { user: coordinador } }) }, from(table) {
    assert.ok(tablas[table], "tabla inesperada: " + table);
    const filters = [];
    let update;
    const query = {
      select() { return this; },
      eq(k, v) { filters.push(r => (k === "context->draft->>movimientoId" ? r.context?.draft?.movimientoId : r[k]) === v); return this; },
      neq(k, v) { filters.push(r => r[k] !== v); return this; },
      not(k, op, v) { assert.equal(op, "is"); return this.neq(k, v); },
      update(values) { update = values; return this; },
      async upsert(values, opts) {
        const row = tablas[table].find(r => r[table === "bot_conversations" ? "phone" : "id"] === (values.phone || values.id));
        if (!row) tablas[table].push(structuredClone(values));
        else if (!opts?.ignoreDuplicates) Object.assign(row, structuredClone(values));
        return { error: null };
      },
      rows() {
        const rows = tablas[table].filter(r => filters.every(f => f(r)));
        if (update) rows.forEach(r => Object.assign(r, update));
        return structuredClone(rows);
      },
      async maybeSingle() { return { data: this.rows()[0] || null }; },
      then(resolve) { return resolve({ data: this.rows() }); },
    };
    return query;
  } };
  return { db, tablas };
}

test("WhatsApp y calendario completan solicitud por audio, corrección, confirmación y cambios de fecha", async t => {
  const { db, tablas } = baseSimulada();
  const servicios = new Map([
    ["https://deno.land/std@0.168.0/http/server.ts", "export const serve = fn => globalThis.handlerWA = fn;"],
    ["https://esm.sh/@supabase/supabase-js@2", "export class SupabaseClient {} export const createClient = () => globalThis.dbWA;"],
  ]);
  const hooks = registerHooks({ resolve(spec, ctx, next) {
    return servicios.has(spec) ? { url: "data:text/javascript," + encodeURIComponent(servicios.get(spec)), shortCircuit: true } : next(spec, ctx);
  } });
  t.after(() => hooks.deregister());
  globalThis.dbWA = db;
  const env = { WHATSAPP_PHONE_NUMBER_ID: "bot", WHATSAPP_TOKEN: "test", OPENROUTER_API_KEY: "test", GROQ_API_KEY: "test" };
  globalThis.Deno = { env: { get: k => env[k] } };
  await import("./index.ts");
  const webhook = globalThis.handlerWA;
  await import("../notify-wa-update/index.ts");
  const notify = globalThis.handlerWA;
  const out = [];
  const answers = [];
  let transcript = "";
  t.mock.method(globalThis, "fetch", async (url, opts) => {
    if (url.includes("openrouter.ai")) {
      assert.ok(answers.length, "llamada al modelo inesperada");
      return Response.json({ choices: [{ message: { content: JSON.stringify(answers.shift()) } }] });
    }
    if (url.includes("audio/transcriptions")) return Response.json({ text: transcript });
    if (url.endsWith("/audio-test")) return Response.json({ url: "https://audio.invalid/fichero", mime_type: "audio/ogg" });
    if (url.includes("audio.invalid")) return new Response("audio simulado");
    assert.ok(url.endsWith("/messages"));
    out.push(JSON.parse(opts.body));
    return Response.json({ messages: [{ id: "wa-test" }] });
  });
  const post = (body, handler = webhook) => handler(new Request("https://test.invalid", { method: "POST", headers: { Authorization: "Bearer coordinador" }, body: JSON.stringify(body) }));
  const enviar = msg => post({ object: "whatsapp_business_account", entry: [{ changes: [{ value: { metadata: { phone_number_id: "bot" }, messages: [{ from: "123", ...msg }] } }] }] });
  const texto = body => enviar({ type: "text", text: { body } });
  const audio = () => enviar({ type: "audio", audio: { id: "audio-test" } });
  const borrador = movimiento => ({ kind: "draft", draft: { intent: "logistica", movimiento } });
  const form = { plantillaCodigo: "desmolde", obra: "55-7", fechaSolicitada: fecha };
  answers.push(borrador({ ...form, fechaSolicitada: null }));
  transcript = "Pedime el desmolde del 55-7";
  await audio();
  assert.match(out.at(-1).text.body, /fecha/);
  answers.push(borrador(form));
  await texto("El 12 de febrero de 2099");
  assert.match(out.at(-1).text.body, /2 × grúa/);
  answers.push({ kind: "question", message: "¿Cuál es el destino corregido?" });
  await texto("Quiero cambiar el destino");
  await texto("sí");
  assert.match(out.at(-1).text.body, /destino corregido/);
  assert.equal(tablas.calendario_eventos.length, 0);
  answers.push(borrador({ ...form, paradas: [{ lugar: "Chubut" }, { lugar: "Pampa" }] }));
  transcript = "No, al revés, desde Chubut a Pampa";
  await audio();
  assert.match(out.at(-1).text.body, /Chubut → Pampa/);
  assert.equal(tablas.calendario_eventos.length, 0);
  await Promise.all([texto("sí"), texto("sí")]);
  assert.equal(tablas.calendario_eventos.length, 1);
  const row = tablas.calendario_eventos[0];
  assert.equal(row.estado, "solicitado");
  assert.equal(row.created_by, solicitante.id);
  assert.equal(row.paradas[0].lugar, "Chubut");
  assert.ok(out.some(m => m.text?.body.includes(row.id)));

  const proponer = async at => {
    Object.assign(row, { estado: "fecha_propuesta", fecha_propuesta: "2099-02-14", hora_propuesta: "11:00", propuesta_por: coordinador.id, propuesta_at: at });
    const res = await post({ movimientoId: row.id, propuestaAt: at, eventType: "fecha_propuesta" }, notify);
    assert.equal((await res.json()).sent, 1);
    return out.at(-1);
  };
  const click = button => enviar({ type: "interactive", interactive: { button_reply: button.reply } });
  const anterior = await proponer("2026-12-04T11:00:00Z");
  const actual = await proponer("2026-12-04T11:05:00Z");
  await click(anterior.interactive.action.buttons[0]);
  assert.equal(row.estado, "fecha_propuesta");
  tablas.user_phones[0].profiles.id = "otro";
  await click(actual.interactive.action.buttons[0]);
  assert.equal(row.estado, "fecha_propuesta");
  tablas.user_phones[0].profiles.id = solicitante.id;
  await click(actual.interactive.action.buttons[1]);
  assert.equal(row.estado, "solicitado");
  assert.equal(row.fecha, fecha);
  env.WHATSAPP_LOGISTICA_PROPUESTA_TEMPLATE = "fecha_logistica_test";
  const plantilla = await proponer("2026-12-04T11:10:00Z");
  const payload = plantilla.template.components[1].parameters[0].payload;
  await enviar({ type: "button", button: { text: "Aceptar fecha", payload } });
  assert.equal(row.estado, "fecha_aceptada");
  await enviar({ type: "button", button: { text: "Aceptar fecha", payload } });
  assert.match(out.at(-1).text.body, /ya cambió o fue respondida/);

  answers.push(borrador(form));
  await texto("Otro desmolde");
  await texto("no");
  assert.equal(tablas.bot_conversations[0].state, "idle");
  const frase = "hola quiero solicitar un flete desde pampa a chubut muebles k52 25";
  const compraErronea = { kind: "draft", draft: { intent: "pedido", title: "Flete", items: [] } };
  answers.push(compraErronea);
  await texto(frase);
  assert.match(out.at(-1).text.body, /fecha/);
  assert.equal(tablas.bot_conversations[0].context.logistica, true);
  const flete = { carga: "Muebles", obra: "K52-25", transportes: [{ tipo: "flete", cantidad: 1 }],
    paradas: [{ lugar: "Pampa" }, { lugar: "Chubut" }], fechaSolicitada: fecha };
  answers.push(borrador(flete));
  await texto("El 12 de febrero de 2099");
  assert.match(out.at(-1).text.body, /Pampa → Chubut/);
  assert.match(out.at(-1).text.body, /K52-25/);
  for (const respuesta of ["No osea es un pedido de flete en logistica", "sí"]) {
    Object.assign(tablas.bot_conversations[0], { state: "awaiting_confirm", context: {
      draft: compraErronea.draft, history: [{ role: "user", content: frase }],
    } });
    answers.push(borrador({ ...flete, fechaSolicitada: null }));
    await texto(respuesta);
    assert.match(out.at(-1).text.body, /fecha/);
    assert.equal(tablas.bot_conversations[0].state, "gathering");
  }
  await texto("cancelar");
  tablas.user_phones[0].profiles.role = "cliente";
  answers.push(borrador(form));
  await texto("Solicitar movimiento");
  assert.match(out.at(-1).text.body, /permiso/);
  assert.equal(tablas.calendario_eventos.length, 1);
  const { chatWithBot } = await import("../_shared/openai.ts");
  for (const intent of ["pedido", "aviso"]) {
    answers.push({ kind: "draft", draft: { intent, title: "Bomba de achique", items: [] } });
    assert.equal((await chatWithBot([], { text: "Bomba de achique" })).draft.intent, intent);
  }
  assert.equal(answers.length, 0);
});
