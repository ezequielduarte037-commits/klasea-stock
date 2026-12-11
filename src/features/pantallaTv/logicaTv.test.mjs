import test from "node:test";
import assert from "node:assert/strict";
import { diasDeLaSemana, leerMovimiento, pleamarDelDia, rangoTexto, rioAlto, turnos } from "./logicaTv.js";

test("hoy y los días hábiles que siguen, sin sábado ni domingo, con el feriado marcado", () => {
  const feriados = new Map([["2026-12-25", { tipo: "feriado", nombre: "Navidad" }], ["2026-12-24", { tipo: "no_laborable", nombre: "Nochebuena" }]]);
  const dias = diasDeLaSemana("2026-12-23", feriados);
  assert.deepEqual(dias.map((d) => d.fecha), ["2026-12-23", "2026-12-24", "2026-12-25", "2026-12-28", "2026-12-29"]);
  assert.equal(dias[0].esHoy, true);
  assert.equal(dias[2].feriado.animacion, "navidad");
  assert.equal(dias[1].feriado, null);
  assert.equal(dias[1].noLaborable, "Nochebuena");
  assert.equal(rangoTexto(dias.map((d) => d.fecha)), "23 al 29 de diciembre");
});

test("un sábado arranca el lunes", () => {
  const dias = diasDeLaSemana("2026-12-12");
  assert.equal(dias[0].fecha, "2026-12-14");
  assert.equal(dias[0].esHoy, false);
  assert.equal(rangoTexto(["2026-12-28", "2027-01-01"]), "28 de diciembre al 1 de enero");
});

test("lee el movimiento como en el pizarrón", () => {
  const otro = { id: "b", obra: "55-5" };
  const m = leerMovimiento({
    id: "a", fecha: "2026-12-09", hora: "08:00:00", estado: "fecha_propuesta", titulo: "Casco", obra: "43 tender",
    transportes: [{ tipo: "grua", cantidad: 2, proveedor: "Grúas Delta" }, { tipo: "camion", cantidad: 1, proveedor: "Degiovani" }],
    paradas: [{ tipo: "origen", lugar: "Galpón Pampa" }, { tipo: "destino", lugar: "Galpón Chubut" }],
    union_estado: "sugerida", viaje_sugerido_id: "b",
  }, [otro]);
  assert.equal(m.hora, "08:00");
  assert.equal(m.recursos, "2 Grúas Delta + Camión Degiovani");
  assert.equal(m.ruta, "Pampa → Chubut");
  assert.equal(m.estado, "A confirmar");
  assert.equal(m.union, "¿Va junto con 55-5?");
  assert.equal(m.dibujo, "grua");
  const h = leerMovimiento({ transportes: [{ tipo: "hidrogrua", cantidad: 1, proveedor: "Hidrogrúas Flor" }], paradas: [{ tipo: "origen", lugar: "Galpón Pampa" }] });
  assert.equal(h.recursos, "Hidrogrúa Flor");
  assert.equal(h.ruta, "En Galpón Pampa");
});

test("la pleamar del pronóstico manda sobre la tabla, y el río entra con pleamar alta", () => {
  const rio = {
    pleamares: { "2026-12-11": [{ hora: "09:09", altura: 1.09 }, { hora: "22:21", altura: 1.45 }], "2026-12-14": [{ hora: "09:24", altura: 0.91 }] },
    pronostico: { correccion: "DIEZ CENTIMETROS SOBRE", extremos: [{ tipo: "PLEAMAR", fecha: "11/12/2026", hora: "23:00", altura: 1.5 }] },
    avisos: [], actual: { altura: 1.2 },
  };
  assert.deepEqual(pleamarDelDia(rio, "2026-12-11"), { hora: "23:00", altura: 1.5, pronostico: true });
  assert.equal(pleamarDelDia(rio, "2026-12-14").altura, 0.91);
  const dias = diasDeLaSemana("2026-12-11");
  assert.equal(rioAlto(rio, dias), false);
  assert.equal(rioAlto({ ...rio, pronostico: { ...rio.pronostico, correccion: "UN METRO SOBRE LOS VALORES" } }, dias), true);
  assert.equal(rioAlto({ ...rio, pleamares: { "2026-12-14": [{ hora: "21:00", altura: 1.7 }] } }, dias), true);
});

test("la vuelta suma el día cargado y el río sólo cuando corresponden", () => {
  const dias = diasDeLaSemana("2026-12-11");
  const cinco = Array.from({ length: 5 }, () => ({}));
  assert.deepEqual(turnos({ dias, movsPorDia: {}, rio: null }).map((t) => t.k), ["semana"]);
  const t = turnos({ dias, movsPorDia: { "2026-12-14": cinco }, rio: { avisos: [{ texto: "Alerta" }] } });
  assert.deepEqual(t.map((x) => x.k), ["semana", "dia", "rio"]);
  assert.equal(t[1].nombre, "LUNES 14");
});

test("avisa grúa con tormenta, lluvia fuerte o viento", async () => {
  const { avisoDelDia } = await import("./logicaTv.js");
  const movs = [{ conGrua: true, realizado: false }];
  assert.equal(avisoDelDia({ movs, clima: { tipo: "tormenta", lluvia: 46, viento: 10 } }), "Un trabajo con grúa y tormenta anunciada.");
  assert.equal(avisoDelDia({ movs, clima: { tipo: "lluvia", lluvia: 70, viento: 10 } }), "Un trabajo con grúa y 70 % de lluvia anunciada.");
  assert.equal(avisoDelDia({ movs, clima: { tipo: "sol", lluvia: 0, viento: 40 } }), "Viento de 40 km/h con un trabajo de grúa.");
  assert.equal(avisoDelDia({ movs: [], clima: { tipo: "tormenta", lluvia: 90, viento: 50 } }), "");
});

test("el aviso corto de la fila dice lo justo", async () => {
  const { avisoCorto } = await import("./logicaTv.js");
  const movs = [{ conGrua: true, realizado: false }];
  assert.equal(avisoCorto({ movs, clima: { tipo: "tormenta", lluvia: 40, viento: 10 } }), "Grúa con tormenta");
  assert.equal(avisoCorto({ movs: [], clima: { tipo: "tormenta", lluvia: 90, viento: 50 } }), "");
  assert.equal(avisoCorto({ movs: [], clima: null, plea: { altura: 1.7, hora: "21:00" } }), "Pleamar alta");
});

test("la corrección del SHN dicha en palabras", async () => {
  const { correccionEnPalabras } = await import("./logicaTv.js");
  assert.equal(correccionEnPalabras("UN METRO SOBRE LOS VALORES INDICADOS EN LAS TABLAS DE MAREA, LUEGO  DISMINUYENDO HASTA COINCIDIR CON ESTOS.-"), "El SHN anuncia el río hasta 1 m más alto que la tabla de mareas y después vuelve a lo normal.");
  assert.equal(correccionEnPalabras("CINCUENTA CENTÍMETROS BAJO LOS VALORES INDICADOS"), "El SHN anuncia el río hasta 50 cm más bajo que la tabla de mareas.");
  assert.equal(correccionEnPalabras("SIN CORRECCIÓN"), "");
});

test("lo que viene: pronóstico primero, la tabla de la misma marea no se repite", async () => {
  const { proximosExtremos, faltaTexto } = await import("./logicaTv.js");
  const rio = {
    pronostico: { extremos: [{ tipo: "BAJAMAR", fecha: "11/12/2026", hora: "17:00", altura: 0.75 }, { tipo: "PLEAMAR", fecha: "11/12/2026", hora: "23:00", altura: 1.5 }] },
    pleamares: { "2026-12-11": [{ hora: "09:09", altura: 1.09 }, { hora: "22:21", altura: 1.45 }], "2026-12-12": [{ hora: "09:14", altura: 1.02 }] },
  };
  const p = proximosExtremos(rio, new Date("2026-12-11T14:33:00"), 3);
  assert.deepEqual(p.map((e) => [e.tipo, e.hora, e.altura]), [["bajamar", "17:00", 0.75], ["pleamar", "23:00", 1.5], ["pleamar", "09:14", 1.02]]);
  assert.equal(faltaTexto(p[0].faltan), "en 2 h 27 min");
  assert.equal(faltaTexto(45), "en 45 min");
});
