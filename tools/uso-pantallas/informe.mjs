// Informe de uso de pantallas (tabla uso_pantallas, desde el 08/12/2026).
// uso: node tools/uso-pantallas/informe.mjs [días=30]
// Lista cada pantalla y pestaña con personas, visitas y horas, y al final las
// rutas de la app que nadie abrió en el período.
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const dias = Number(process.argv[2]) || 30;
const sql = `
select u.ruta, u.tab,
       count(distinct u.user_id) personas,
       string_agg(distinct coalesce(p.role::text, '?'), ',') roles,
       sum(u.visitas) visitas,
       round(sum(u.segundos) / 3600.0, 1) horas,
       count(distinct u.dia) dias,
       max(u.dia) ultimo
from public.uso_pantallas u
left join public.profiles p on p.id = u.user_id
where u.dia >= current_date - ${dias}
group by 1, 2
order by visitas desc`;
// La consulta va por archivo: con varias líneas, pasada como argumento se rompe en Windows.
const archivo = path.join(os.tmpdir(), `uso-pantallas-${process.pid}.sql`);
fs.writeFileSync(archivo, sql);
let salida;
try {
  salida = execFileSync("npx", ["supabase", "db", "query", "--linked", "--read-only", "-o", "json", "-f", `"${archivo}"`], {
    encoding: "utf8", shell: true, stdio: ["ignore", "pipe", "inherit"], cwd: new URL("../..", import.meta.url),
  });
} finally {
  fs.rmSync(archivo, { force: true });
}
const filas = JSON.parse(salida.slice(salida.indexOf("{"))).rows;

console.log(`Uso de pantallas, últimos ${dias} días\n`);
console.log(["visitas", "horas", "personas", "días", "último", "roles", "pantalla"].join("\t"));
for (const f of filas) {
  console.log([f.visitas, f.horas, f.personas, f.dias, f.ultimo, f.roles, f.ruta + (f.tab ? ` · ${f.tab}` : "")].join("\t"));
}

const app = fs.readFileSync(new URL("../../src/App.jsx", import.meta.url), "utf8");
const rutasApp = [...new Set([...app.matchAll(/path="([^"]+)"/g)].map((m) => m[1].toLowerCase().replace(/:[a-z]+/gi, (p) => (/id$/i.test(p) ? ":id" : ":token"))))];
const usadas = new Set(filas.map((f) => f.ruta));
const sinUso = rutasApp.filter((r) => r !== "*" && !usadas.has(r) && !/^\/(login|proveedor|pieza)/.test(r));
console.log(`\nRutas que nadie abrió (${sinUso.length}):`);
for (const r of sinUso.sort()) console.log("  " + r);
