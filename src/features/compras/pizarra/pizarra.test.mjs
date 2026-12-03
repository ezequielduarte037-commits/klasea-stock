import test from "node:test";
import assert from "node:assert/strict";
import { armarAgenda, celda, coincideProveedor, isoFecha, lineaDe, proveedoresDeProducto, repartirItems, semanaDe } from "./pizarra.js";

const HOY = new Date(2026, 11, 3); // jueves 03/12/2026
const col = (extra = {}) => ({ id: "c1", nombre: "Trimer", tipo: "proveedor", lineas: null, orden: 1, ...extra });
const obra = (extra = {}) => ({ id: "o1", codigo: "52-28", linea: "52", desmolde: "2027-02-01", ...extra });

test("lineaDe saca la K y respeta las variantes", () => {
  assert.equal(lineaDe("K52"), "52");
  assert.equal(lineaDe("37 GTX"), "37 GTX");
  assert.equal(lineaDe("K43 Tender"), "43 TENDER");
  assert.equal(lineaDe("", "55-6"), "55");
});

test("la semana de la línea manda sobre la general", () => {
  const semanas = new Map([["c1|*", -4], ["c1|55", -6]]);
  assert.deepEqual(semanaDe(semanas, "c1", "52"), { semana: -4, deLinea: false });
  assert.deepEqual(semanaDe(semanas, "c1", "55"), { semana: -6, deLinea: true });
  assert.equal(semanaDe(semanas, "c2", "52"), null);
});

test("fecha de pedido = desmolde + semanas, y el tono según cuánto falta", () => {
  const semanas = new Map([["c1|*", -4]]);
  const c = celda({ obra: obra(), columna: col(), semanas, hoy: HOY });
  assert.equal(isoFecha(c.fecha), "2027-01-04");
  assert.equal(c.clave, "proximo");
  assert.equal(celda({ obra: obra({ desmolde: "2027-03-01" }), columna: col(), semanas, hoy: HOY }).clave, "tiempo");

  const ya = celda({ obra: obra({ desmolde: "2027-01-01" }), columna: col(), semanas, hoy: HOY });
  assert.equal(isoFecha(ya.fecha), "2026-12-04");
  assert.equal(ya.clave, "ya");

  const vencido = celda({ obra: obra({ desmolde: "2026-12-20" }), columna: col(), semanas, hoy: HOY });
  assert.equal(vencido.clave, "vencido");
});

test("lo de un barco desmoldado hace rato queda para confirmar, no en rojo", () => {
  const semanas = new Map([["c1|*", 0]]);
  const c = celda({ obra: obra({ desmolde: "2026-05-04" }), columna: col(), semanas, hoy: HOY });
  assert.equal(c.clave, "confirmar");
  // Recién desmoldado y atrasado: rojo.
  const r = celda({ obra: obra({ desmolde: "2026-11-23" }), columna: col(), semanas, hoy: HOY });
  assert.equal(r.clave, "vencido");
});

test("el estado guardado manda y avisa si la llegada prometida pasó", () => {
  const semanas = new Map([["c1|*", -4]]);
  const estado = { estado: "pedido", fecha_pedido: "2026-11-20", fecha_llegada: "2026-12-01" };
  const c = celda({ obra: obra(), columna: col(), estado, semanas, hoy: HOY });
  assert.equal(c.clave, "pedido");
  assert.equal(c.tono, "naranja");
  assert.equal(c.llegadaVencida, true);
});

test("una columna con alcance no aplica a otras líneas", () => {
  const c = celda({ obra: obra({ linea: "37" }), columna: col({ lineas: ["52", "55"] }), semanas: new Map(), hoy: HOY });
  assert.equal(c.aplica, false);
  const sin = celda({ obra: obra(), columna: col(), semanas: new Map(), hoy: HOY });
  assert.equal(sin.clave, "sin_regla");
});

test("la agenda agrupa por carril y por proveedor", () => {
  const semanas = new Map([["c1|*", -4], ["c2|*", 0]]);
  const trimer = col();
  const bronce = col({ id: "c2", nombre: "Broncería", tipo: "rubro", orden: 2 });
  const obras = [
    obra({ id: "a", codigo: "55-6", linea: "55", desmolde: "2026-12-28" }), // Trimer 30/11 vencido · bronce 28/12
    obra({ id: "b", codigo: "52-28", desmolde: "2027-01-02" }), // Trimer 05/12 esta semana
  ];
  const casilleros = obras.flatMap((o) => [trimer, bronce].map((columna) => ({ obra: o, columna, c: celda({ obra: o, columna, semanas, hoy: HOY }) })));
  const agenda = armarAgenda(casilleros, HOY);
  const por = Object.fromEntries(agenda.map((c) => [c.clave, c]));
  assert.equal(por.atrasado.total, 1);
  assert.equal(por.atrasado.grupos[0].columna.nombre, "Trimer");
  assert.equal(por.semana.total, 1);
  assert.equal(por.semana.grupos[0].barcos[0].obra.codigo, "52-28");
  assert.equal(por.mes.total, 2);
});

test("los proveedores compuestos coinciden con cada parte", () => {
  assert.ok(coincideProveedor("Janored/2001", "2001"));
  assert.ok(coincideProveedor("Trimer", "Baron/Trimer"));
  assert.ok(!coincideProveedor("Baron", "Iriarte"));
});

test("cada ítem va a la columna de su proveedor y si no a la de su rubro", () => {
  const columnas = [col(), col({ id: "c2", nombre: "Mecánica", tipo: "rubro" })];
  const necesidades = [
    { obraId: "o1", linea: "52", proveedor: "Trimer", rubro: "Mecánica", descripcion: "Flap" },
    { obraId: "o1", linea: "52", proveedor: "Gaona", rubro: "Mecánica", descripcion: "Codo" },
    { obraId: "o1", linea: "52", proveedor: "Gaona", rubro: "Broncería", descripcion: "Válvula" },
  ];
  const m = repartirItems(necesidades, columnas);
  assert.deepEqual(m.get("c1|o1").map((x) => x.descripcion), ["Flap"]);
  assert.deepEqual(m.get("c2|o1").map((x) => x.descripcion), ["Codo"]);
  assert.equal(m.size, 2);
});

test("principal: manda lo que eligió Compras salvo que haya un precio más nuevo", () => {
  const malacate = { ficha: "Trimer", elegidoAt: "2026-12-03T14:00:00Z", precios: [{ nombre: "Baron", fecha: "2026-09-02" }], vinculos: [] };
  assert.deepEqual(proveedoresDeProducto(malacate), { principal: "Trimer", alternativos: ["Baron"] });
  // Sin elección: el del último precio, y la ficha y los vínculos quedan de alternativos.
  const termica = { ficha: "", precios: [{ nombre: "Trimer", fecha: "2025-12-29" }], vinculos: ["Flojumar"] };
  assert.deepEqual(proveedoresDeProducto(termica), { principal: "Trimer", alternativos: ["Flojumar"] });
  // Un precio posterior a la elección vuelve a mandar.
  const despues = { ...malacate, precios: [{ nombre: "Baron", fecha: "2027-01-10" }] };
  assert.equal(proveedoresDeProducto(despues).principal, "Baron");
  // "Baron/Trimer" son dos casas.
  assert.deepEqual(proveedoresDeProducto({ ficha: "Baron/Trimer", precios: [{ nombre: "Trimer", fecha: "2025-12-29" }] }).alternativos, ["Baron"]);
});

test("la columna de un proveedor sabe lo que vende como alternativo", () => {
  const trimer = col();
  const baron = col({ id: "c2", nombre: "Baron" });
  const necesidades = [
    { obraId: "o1", linea: "37", material_id: "m1", proveedor: "Baron", rubro: "Mecánica", descripcion: "Malacate" },
    { obraId: "o1", linea: "37", material_id: "m2", proveedor: "Flojumar", rubro: "Electricidad", descripcion: "Térmica" },
  ];
  const provs = new Map([
    ["m1", { principal: "Baron", alternativos: ["Trimer"] }],
    ["m2", { principal: "Trimer", alternativos: [] }],
  ]);
  const m = repartirItems(necesidades, [trimer, baron], provs);
  assert.deepEqual(m.get("c2|o1").map((x) => x.descripcion), ["Malacate"]);
  assert.deepEqual(m.get("c1|o1").map((x) => x.descripcion), ["Térmica"]);
  assert.deepEqual(m.tambien.get("c1|o1").map((x) => x.descripcion), ["Malacate"]);
  assert.equal(m.tambien.get("c2|o1"), undefined);
  // La ficha vieja (Flojumar) queda como alternativo del principal nuevo.
  assert.deepEqual(m.get("c1|o1")[0].alternativos, ["Flojumar"]);
});
