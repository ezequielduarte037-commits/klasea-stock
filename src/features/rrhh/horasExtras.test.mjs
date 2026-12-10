import assert from "node:assert/strict";
import { test } from "node:test";
import { calcularExtras } from "./horasExtras.js";

test("divide el sábado a las 13 y cuenta el tramo al 100% por minuto", () => {
  const sabado = (entrada, salida) => calcularExtras({ diaSemana: 6, entrada, salida });
  assert.deepEqual(sabado(7 * 60, 15 * 60), { extra: 360, sabado100: 120 });
  assert.deepEqual(sabado(6 * 60, 13 * 60), { extra: 360, sabado100: 0 });
  assert.deepEqual(sabado(12 * 60 + 40, 13 * 60 + 20), { extra: 0, sabado100: 20 });
  assert.deepEqual(sabado(14 * 60, 14 * 60 + 12), { extra: 0, sabado100: 12 });
});

test("descuenta de cada tramo la parte de la salida que cruza las 13", () => {
  assert.deepEqual(calcularExtras({
    diaSemana: 6,
    entrada: 7 * 60,
    salida: 15 * 60,
    ausencias: [{ desde: 12 * 60 + 30, hasta: 13 * 60 + 30 }],
  }), { extra: 330, sabado100: 90 });
});

test("un feriado de sábado y las fichadas incompletas no generan extras de sábado", () => {
  const turno = { diaSemana: 6, entrada: 7 * 60, salida: 16 * 60 };
  const sinExtras = { extra: 0, sabado100: 0 };
  assert.deepEqual(calcularExtras({ ...turno, feriado: true }), sinExtras);
  assert.deepEqual(calcularExtras({ ...turno, salida: null }), sinExtras);
  assert.deepEqual(calcularExtras({ ...turno, entrada: null }), sinExtras);
});

test("mantiene el corte y el redondeo de lunes a viernes y el criterio de domingos", () => {
  const turno = { diaSemana: 5, entrada: 7 * 60 };
  assert.deepEqual(calcularExtras({ ...turno, salida: 16 * 60 + 29 }), { extra: 0, sabado100: 0 });
  assert.deepEqual(calcularExtras({ ...turno, salida: 17 * 60 + 45 }), { extra: 120, sabado100: 0 });
  assert.deepEqual(calcularExtras({ ...turno, diaSemana: 0, salida: 18 * 60 }), { extra: 0, sabado100: 0 });
});

test("calcula extras comunes con solo salida cuando fichar es opcional", () => {
  const turno = { diaSemana: 3, entrada: null, fichadaOpcional: true };
  for (const [hora, minuto, esperado] of [[16, 0, 0], [16, 29, 0], [16, 30, 30], [17, 50, 120], [18, 19, 150], [19, 0, 180]]) {
    assert.deepEqual(calcularExtras({ ...turno, salida: hora * 60 + minuto }), { extra: esperado, sabado100: 0 });
  }
});

test("conserva la entrada real y requiere las dos fichadas cuando no aplica solo salida", () => {
  const turno = { diaSemana: 4, entrada: null, salida: 18 * 60 + 19, fichadaOpcional: true };
  assert.equal(calcularExtras({ ...turno, entrada: 17 * 60 }).extra, 90);
  for (const cambio of [{ fichadaOpcional: false }, { feriado: true }, { diaSemana: 6 }, { diaSemana: 0 }, { salida: null }]) {
    assert.deepEqual(calcularExtras({ ...turno, ...cambio }), { extra: 0, sabado100: 0 });
  }
});
