import test from 'node:test';
import assert from 'node:assert/strict';

globalThis.Deno = { env: { get: (key) => key === 'OPENROUTER_API_KEY' ? 'test-key' : undefined } };
const { extraerComprobantePDF, extraerComprobanteImagen, extraerComprobanteTexto, OpenRouterRequestError } = await import('./openai.ts');
const documento = { tipo_documento: 'remito', es_comprobante: true, proveedor: 'Rebollar', numero: 'R-123', items: [{ codigo: 'M0047', descripcion: 'Tornillo 4 x 20', cantidad: 3, unidad: 'caja' }] };
const respuesta = (content = documento, finish_reason = 'stop') => new Response(JSON.stringify({ choices: [{ finish_reason, message: { content: typeof content === 'string' ? content : JSON.stringify(content) } }] }));
const saturado = () => new Response(JSON.stringify({ error: { message: 'Failed to parse the file: The document parsing engine is currently rate limited. Please retry shortly.' } }), { status: 400 });
const pdf = () => extraerComprobantePDF({ base64: 'fixture', proveedorConocido: 'Rebollar' });
async function simular(t, respuestas, run) {
  const original = globalThis.fetch;
  const llamadas = [];
  globalThis.fetch = async (_url, opts) => {
    llamadas.push(JSON.parse(opts.body));
    assert.ok(opts.signal, 'toda llamada tiene límite de tiempo');
    const next = respuestas.shift();
    assert.ok(next, 'no hacer llamadas adicionales');
    return next();
  };
  t.after(() => { globalThis.fetch = original; });
  await run(llamadas);
  assert.equal(respuestas.length, 0);
}

test('JSON cortado: reintenta PDF nativo antes de usar OCR y aumenta el límite de salida', async t => {
  await simular(t, [() => respuesta('{"items":[', 'length'), () => respuesta()], async llamadas => {
    const d = await pdf();
    assert.equal(d.items[0].codigo, 'M0047');
    assert.deepEqual(llamadas.map(x => x.plugins[0].pdf.engine), ['native', 'native']);
    assert.deepEqual(llamadas.map(x => x.max_tokens), [16000, 32000]);
  });
});
test('JSON inválido sin finish_reason length también se reintenta', async t => {
  await simular(t, [() => respuesta('{"proveedor":"REBOLLAR'), () => respuesta()], async llamadas => {
    assert.equal((await pdf()).items.length, 1);
    assert.equal(llamadas.length, 2);
  });
});
test('saturación del parser informada como 400 se reintenta', async t => {
  await simular(t, [saturado, () => respuesta()], async () => assert.equal((await pdf()).numero, 'R-123'));
});
test('JSON inválido y servicios saturados conservan la causa sin acceder a null.items', async t => {
  await simular(t, [() => respuesta('null'), () => respuesta('null'), saturado, saturado, saturado], async llamadas => {
    await assert.rejects(pdf, e => e instanceof OpenRouterRequestError && e.code === 'parser_rate_limited');
    assert.deepEqual(llamadas.map(x => x.plugins[0].pdf.engine), ['native', 'native', 'native', 'native', 'mistral-ocr']);
  });
});
test('PDF sin renglones: otro modelo recupera la lectura del archivo completo', async t => {
  await simular(t, [() => respuesta({ ...documento, items: [] }), () => respuesta()], async () => assert.equal((await pdf()).items[0].cantidad, 3));
});
test('PDF sin productos y OCR fallido no se devuelve como éxito vacío', async t => {
  await simular(t, [() => respuesta({ ...documento, items: [] }), saturado, saturado, saturado], async () => {
    await assert.rejects(pdf, e => e instanceof OpenRouterRequestError && e.code === 'parser_rate_limited');
  });
});
test('PDF nativo con renglones legibles y emisor ausente no paga un segundo parser para el membrete', async t => {
  await simular(t, [() => respuesta({ ...documento, proveedor: null })], async llamadas => {
    const d = await extraerComprobantePDF({ base64: 'fixture' });
    assert.equal(d.items.length, 1);
    assert.equal(d.proveedor, null);
    assert.equal(llamadas[0].plugins[0].pdf.engine, 'native');
  });
});

test('PDF de Rebollar se manda completo a Gemini sin depender del parser externo', async t => {
  await simular(t, [() => respuesta()], async llamadas => {
    const d = await pdf();
    assert.equal(d.numero, 'R-123');
    assert.equal(llamadas[0].plugins[0].pdf.engine, 'native');
    assert.equal(llamadas[0].messages[1].content[1].file.file_data, 'data:application/pdf;base64,fixture');
  });
});

test('una fila null de la IA reintenta la lectura completa en vez de fallar al normalizar', async t => {
  await simular(t, [() => respuesta({ ...documento, items: [null] }), () => respuesta()], async () => {
    assert.equal((await pdf()).items[0].codigo, 'M0047');
  });
});

test('modelos sin PDF nativo conservan parser compatible y recuperación con modelo nativo', async t => {
  const getOriginal = Deno.env.get;
  Deno.env.get = (key) => key === 'OPENROUTER_MODEL_EXTRACT' ? 'openai/gpt-4o' : getOriginal(key);
  let extraerSinNativo;
  try { ({ extraerComprobantePDF: extraerSinNativo } = await import('./openai.ts?modelo-sin-pdf-nativo')); }
  finally { Deno.env.get = getOriginal; }
  await simular(t, [() => respuesta({ ...documento, items: [] }), () => respuesta()], async llamadas => {
    assert.equal((await extraerSinNativo({ base64: 'fixture', proveedorConocido: 'Rebollar' })).items[0].codigo, 'M0047');
    assert.deepEqual(llamadas.map(x => x.plugins[0].pdf.engine), ['cloudflare-ai', 'native']);
  });
});

test('timeout del modelo principal cambia de modelo sin gastar el plazo en un reintento idéntico', async t => {
  let ahora = Date.now();
  t.mock.method(Date, 'now', () => ahora);
  const plazos = [];
  t.mock.method(AbortSignal, 'timeout', ms => { plazos.push(ms); return new AbortController().signal; });
  await simular(t, [() => { ahora += 35_000; throw new DOMException('Signal timed out.', 'TimeoutError'); }, () => respuesta()], async llamadas => {
    assert.equal((await pdf()).items[0].codigo, 'M0047');
    assert.deepEqual(llamadas.map(x => x.model), ['google/gemini-3.5-flash', 'google/gemini-3.1-flash-lite']);
    assert.deepEqual(plazos, [35_000, 45_000]);
    assert.deepEqual(llamadas[1].reasoning, { enabled: false });
    assert.equal(llamadas[1].messages[1].content[1].file.file_data, llamadas[0].messages[1].content[1].file.file_data);
  });
});

test('dos modelos agotados dejan una reserva efectiva para que el OCR sí alcance a ejecutarse', async t => {
  let ahora = Date.now();
  const inicio = ahora;
  t.mock.method(Date, 'now', () => ahora);
  const plazos = [];
  t.mock.method(AbortSignal, 'timeout', ms => { plazos.push(ms); return new AbortController().signal; });
  await simular(t, [
    () => { ahora += 35_000; throw new DOMException('Signal timed out.', 'TimeoutError'); },
    () => { ahora += 45_000; throw new DOMException('Signal timed out.', 'TimeoutError'); },
    () => { ahora += 15_000; return respuesta(); },
  ], async llamadas => {
    assert.equal((await pdf()).numero, 'R-123');
    assert.deepEqual(llamadas.map(x => x.plugins[0].pdf.engine), ['native', 'native', 'mistral-ocr']);
    assert.deepEqual(plazos, [35_000, 45_000, 20_000]);
    assert.ok(ahora - inicio < 110_000);
  });
});

test('si todas las vías agotan su tiempo se informa timeout y no se inicia otro intento', async t => {
  let ahora = Date.now();
  t.mock.method(Date, 'now', () => ahora);
  t.mock.method(AbortSignal, 'timeout', () => new AbortController().signal);
  const agotar = ms => () => { ahora += ms; throw new DOMException('Signal timed out.', 'TimeoutError'); };
  await simular(t, [agotar(35_000), agotar(45_000), agotar(20_000)], async llamadas => {
    await assert.rejects(pdf, e => e instanceof OpenRouterRequestError && e.code === 'timeout');
    assert.equal(llamadas.length, 3);
  });
});

test('crédito agotado en el modelo de respaldo no dispara OCR adicional', async t => {
  await simular(t, [() => { throw new DOMException('Signal timed out.', 'TimeoutError'); }, () => new Response('{"error":{"message":"Insufficient credits"}}', { status: 402 })], async () => {
    await assert.rejects(pdf, e => e instanceof OpenRouterRequestError && e.status === 402);
  });
});
test('crédito agotado falla directamente, sin pagar otra vía de OCR', async t => {
  await simular(t, [() => new Response('{"error":{"message":"Insufficient credits"}}', { status: 402 })], async () => {
    await assert.rejects(pdf, e => e instanceof OpenRouterRequestError && e.status === 402);
  });
});
test('un documento clasificado como otro no dispara OCR para inventar productos', async t => {
  await simular(t, [() => respuesta({ tipo_documento: 'otro', es_comprobante: false, items: [] })], async () => assert.deepEqual((await pdf()).items, []));
});
test('foto y texto conservan código y unidad para emparejar el catálogo de consumibles', async t => {
  await simular(t, [() => respuesta(), () => respuesta()], async () => {
    for (const d of [await extraerComprobanteImagen({ base64: 'fixture', mimeType: 'image/jpeg' }), await extraerComprobanteTexto({ text: 'remito de prueba' })]) {
      assert.equal(d.items[0].codigo, 'M0047');
      assert.equal(d.items[0].unidad, 'caja');
    }
  });
});
test('acepta un objeto completo rodeado solo por fences de markdown', async t => {
  await simular(t, [() => respuesta('```json\n' + JSON.stringify(documento) + '\n```')], async () => assert.equal((await pdf()).items.length, 1));
});

test('Gemini 3 envuelve el documento en una lista: se acepta igual', async t => {
  await simular(t, [() => respuesta([documento])], async llamadas => {
    const d = await pdf();
    assert.equal(d.items[0].codigo, 'M0047');
    assert.equal(llamadas.length, 1);
  });
});
test('varios comprobantes en una lista juntan renglones y números; lo que no es comprobante no suma', async t => {
  const otro = { ...documento, numero: 'R-124', items: [{ codigo: 'C0032', descripcion: 'Cinta', cantidad: 2 }] };
  const ajeno = { tipo_documento: 'otro', es_comprobante: false, items: [{ codigo: 'X', descripcion: 'no', cantidad: 1 }] };
  await simular(t, [() => respuesta([documento, otro, ajeno])], async () => {
    const d = await pdf();
    assert.deepEqual(d.items.map(i => i.codigo), ['M0047', 'C0032']);
    assert.equal(d.numero, 'R-123 / R-124');
  });
});
