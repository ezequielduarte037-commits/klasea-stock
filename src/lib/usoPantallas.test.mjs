import test from "node:test";
import assert from "node:assert/strict";
import { normalizarRuta, tabDeBusqueda } from "./usoPantallas.js";

test("las rutas con ids o tokens cuentan como una sola pantalla", () => {
  assert.equal(normalizarRuta("/sobrantes-obra/6f83a209-1227-4ab0-b592-ee04b2f5093e"), "/sobrantes-obra/:id");
  assert.equal(normalizarRuta("/pieza/k43softtop2026a9f3"), "/pieza/:token");
  assert.equal(normalizarRuta("/Madera/"), "/madera");
  assert.equal(normalizarRuta(""), "/");
  assert.equal(normalizarRuta("/obras/12"), "/obras/:n");
});

test("la pestaña sale del parámetro tab", () => {
  assert.equal(tabDeBusqueda("?tab=Stock"), "Stock");
  assert.equal(tabDeBusqueda("?obra=52-27"), "");
  assert.equal(tabDeBusqueda(""), "");
});
