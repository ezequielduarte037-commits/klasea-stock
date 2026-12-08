import test from "node:test";
import assert from "node:assert/strict";
import { primerRenglonPedible, renglonSePuedePedir } from "./renglonPedible.js";

test("lo pendiente, pedido o comprado se puede pedir", () => {
  for (const estado of ["pendiente", "pedido", "comprado", "", null]) {
    assert.equal(renglonSePuedePedir({ estado }), true, String(estado));
  }
});

test("lo que está en el pañol o ya salió no vuelve a pedido", () => {
  assert.equal(renglonSePuedePedir({ estado: "egresado" }), false);
  assert.equal(renglonSePuedePedir({ estado: "en_panol", recepcion_estado: "recibido" }), false);
  assert.equal(renglonSePuedePedir({ estado: "parcial" }), false);
  assert.equal(renglonSePuedePedir({ estado: "pendiente", cantidad_egresada: 1 }), false);
  assert.equal(renglonSePuedePedir({ estado: "pendiente", egreso_at: "2026-11-25" }), false);
  assert.equal(renglonSePuedePedir(null), false);
});

test("un renglón que ya tiene su ítem de Compras no se re-engancha", () => {
  assert.equal(renglonSePuedePedir({ estado: "pedido", purchase_request_item_id: "pri-1" }), false);
  const filas = [
    { id: "ya-pedido", estado: "pedido", purchase_request_item_id: "pri-1" },
    { id: "libre", estado: "pendiente" },
  ];
  assert.equal(primerRenglonPedible(["ya-pedido", "libre"], filas), "libre");
});

test("neón 55-2: si la fila hija retirada viene primero, se elige la pendiente", () => {
  const filas = [
    { id: "hija", estado: "egresado", cantidad_egresada: 1 },
    { id: "madre", estado: "pendiente" },
  ];
  assert.equal(primerRenglonPedible(["hija", "madre"], filas), "madre");
});

test("si todo ya está en el pañol no se marca ningún renglón", () => {
  const filas = [{ id: "a", estado: "egresado" }, { id: "b", estado: "en_panol", recepcion_estado: "recibido" }];
  assert.equal(primerRenglonPedible(["a", "b"], filas), null);
});
