// Escribe supabase/esquema-vivo/: una copia de lo que corre en producción (funciones y triggers).
// Es la referencia para redefinir una función: partir de acá, no de la última migración.
// Uso: node tools/drift-base/esquema.mjs <carpeta de bajar.sh>
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const carpeta = process.argv[2];
if (!carpeta) { console.error("uso: node tools/drift-base/esquema.mjs <carpeta>"); process.exit(1); }
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const destino = path.join(raiz, "supabase/esquema-vivo");
const leer = (n) => JSON.parse(fs.readFileSync(path.join(carpeta, n + ".json"), "utf8"));
const funcs = leer("funcs");
const trigs = leer("trigs");
const lf = (s) => s.replace(/\r\n/g, "\n").replace(/[ \t]+$/gm, "");

fs.rmSync(path.join(destino, "funciones"), { recursive: true, force: true });
fs.mkdirSync(path.join(destino, "funciones"), { recursive: true });
const porNombre = new Map();
for (const f of funcs) { if (!porNombre.has(f.nombre)) porNombre.set(f.nombre, []); porNombre.get(f.nombre).push(f); }
for (const [nombre, lista] of porNombre) {
  lista.sort((a, b) => a.args.localeCompare(b.args));
  const txt = lista.map((f) => lf(f.def).trimEnd() + ";\n").join("\n");
  fs.writeFileSync(path.join(destino, "funciones", nombre + ".sql"), txt);
}
const porTabla = new Map();
for (const t of trigs) { if (!porTabla.has(t.tabla)) porTabla.set(t.tabla, []); porTabla.get(t.tabla).push(t); }
let trigTxt = "-- Triggers de producción, por tabla. Generado por tools/drift-base/esquema.mjs: no editar a mano.\n";
for (const tabla of [...porTabla.keys()].sort()) {
  const lista = porTabla.get(tabla).filter((t) => t.nombre !== "trg_bloquear_escritura_cuenta_demo");
  if (!lista.length) continue;
  trigTxt += `\n-- ${tabla}\n`;
  for (const t of lista.sort((a, b) => a.nombre.localeCompare(b.nombre))) trigTxt += lf(t.def) + ";" + (t.habilitado === "D" ? "  -- DESHABILITADO" : "") + "\n";
}
trigTxt += `\n-- Además, trg_bloquear_escritura_cuenta_demo en ${trigs.filter((t) => t.nombre === "trg_bloquear_escritura_cuenta_demo").length} tablas (cuentas demo de sólo lectura).\n`;
fs.writeFileSync(path.join(destino, "triggers.sql"), trigTxt);
console.log(`esquema-vivo: ${porNombre.size} archivos de funciones (${funcs.length} con sobrecargas), ${trigs.length} triggers`);
