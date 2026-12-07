// Diferencias entre producción, las migraciones del repo y lo que llama la app (07/12/2026).
// Uso: node tools/drift-base/comparar.mjs <carpeta de bajar.sh> [--json]
// Lo ya revisado está en conocidos.json (clave → explicación). Sale con código 1 si aparece algo nuevo.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const carpeta = process.argv[2];
if (!carpeta) { console.error("uso: node tools/drift-base/comparar.mjs <carpeta>"); process.exit(2); }
const aqui = path.dirname(fileURLToPath(import.meta.url));
const raiz = path.resolve(aqui, "../..");
const leer = (n) => JSON.parse(fs.readFileSync(path.join(carpeta, n + ".json"), "utf8"));
const vivas = leer("funcs"), trigs = leer("trigs"), colsRows = leer("cols"), idxRows = leer("idx"), polRows = leer("pol");
const conocidos = JSON.parse(fs.readFileSync(path.join(aqui, "conocidos.json"), "utf8"));

const norm = (s) => s.replace(/\r\n/g, "\n").split("\n").map((l) => l.replace(/\s+$/, "")).join("\n").trim();
const normFuerte = (s) => norm(s).replace(/--[^\n]*/g, "").replace(/\s+/g, "").replace(/;+$/, "").toLowerCase();
function cuerpoDesde(txt, desde) {
  const re = /\$([A-Za-z_0-9]*)\$/g; re.lastIndex = desde;
  const m = re.exec(txt); if (!m) return null;
  const ini = m.index + m[0].length, fin = txt.indexOf(m[0], ini);
  return fin < 0 ? null : { cuerpo: txt.slice(ini, fin), fin: fin + m[0].length };
}
function partirArgs(args) {
  const partes = []; let prof = 0, cur = "";
  for (const ch of args) { if (ch === "(") prof++; if (ch === ")") prof--; if (ch === "," && prof === 0) { partes.push(cur); cur = ""; } else cur += ch; }
  if (cur.trim()) partes.push(cur);
  return partes;
}
function tiposArgs(args) {
  return partirArgs(args).map((p) => {
    let x = p.replace(/\s+default\s+[\s\S]*$/i, "").replace(/\s*=\s*[\s\S]*$/, "").trim().toLowerCase().replace(/^(inout|in|out|variadic)\s+/, "");
    const w = x.split(/\s+/);
    if (w.length > 1 && !/^(double precision|character varying|timestamp with(out)? time zone|time with(out)? time zone)/.test(x)) w.shift();
    return w.join(" ").replace(/^public\./, "").replace(/^character varying/, "varchar").replace(/^timestamp with time zone/, "timestamptz")
      .replace(/^timestamp without time zone/, "timestamp").replace(/^(integer|int4)$/, "int").replace(/^boolean$/, "bool").replace(/^double precision/, "float8");
  }).join(",");
}

// ── migraciones ──
const migDir = path.join(raiz, "supabase/migrations");
const archivos = fs.readdirSync(migDir).filter((f) => f.endsWith(".sql")).sort().map((f) => ({ f, txt: fs.readFileSync(path.join(migDir, f), "utf8") }));
const repo = new Map();
const id = `"?(?:public\\.|storage\\.)?"?`;
const borrados = { tabla: new Set(), col: new Set(), idx: new Set(), func: new Set(), trig: new Set(), pol: new Set() };
const creados = [];
for (const a of archivos) {
  const txt = a.txt;
  const reF = /create\s+(?:or\s+replace\s+)?(?:function|procedure)\s+(?:"?public"?\.)?"?([a-z_0-9]+)"?\s*\(/gi;
  let m;
  while ((m = reF.exec(txt))) {
    let i = m.index + m[0].length, prof = 1; const ini = i;
    while (i < txt.length && prof > 0) { if (txt[i] === "(") prof++; else if (txt[i] === ")") prof--; i++; }
    const c = cuerpoDesde(txt, i); if (!c) continue;
    const n = m[1].toLowerCase();
    if (!repo.has(n)) repo.set(n, []);
    repo.get(n).push({ archivo: a.f, pos: m.index, tipos: tiposArgs(txt.slice(ini, i - 1)), cuerpo: c.cuerpo });
    reF.lastIndex = c.fin;
  }
  for (const d of txt.matchAll(/drop\s+(?:function|procedure)\s+(?:if\s+exists\s+)?(?:"?public"?\.)?"?([a-z_0-9]+)"?\s*(\(([^)]*)\))?/gi)) {
    const n = d[1].toLowerCase(); if (!repo.has(n)) repo.set(n, []);
    repo.get(n).push({ archivo: a.f, pos: d.index, tipos: d[3] != null ? tiposArgs(d[3]) : null, borrada: true });
  }
  const t = txt.replace(/--[^\n]*/g, "");
  for (const x of t.matchAll(new RegExp(`drop\\s+table\\s+(?:if\\s+exists\\s+)?${id}([a-z_0-9]+)`, "gi"))) borrados.tabla.add(x[1].toLowerCase());
  for (const x of t.matchAll(new RegExp(`alter\\s+table\\s+(?:if\\s+exists\\s+)?(?:only\\s+)?${id}([a-z_0-9]+)"?\\s+drop\\s+column\\s+(?:if\\s+exists\\s+)?"?([a-z_0-9]+)`, "gi"))) borrados.col.add(`${x[1]}.${x[2]}`.toLowerCase());
  for (const x of t.matchAll(new RegExp(`drop\\s+index\\s+(?:if\\s+exists\\s+)?${id}([a-z_0-9]+)`, "gi"))) borrados.idx.add(x[1].toLowerCase());
  for (const x of t.matchAll(new RegExp(`drop\\s+(?:function|procedure)\\s+(?:if\\s+exists\\s+)?${id}([a-z_0-9]+)`, "gi"))) borrados.func.add(x[1].toLowerCase());
  for (const x of t.matchAll(new RegExp(`drop\\s+trigger\\s+(?:if\\s+exists\\s+)?"?([a-z_0-9]+)"?\\s+on\\s+${id}([a-z_0-9]+)`, "gi"))) borrados.trig.add(`${x[2]}.${x[1]}`.toLowerCase());
  for (const x of t.matchAll(new RegExp(`drop\\s+policy\\s+(?:if\\s+exists\\s+)?"([^"]+)"\\s+on\\s+${id}([a-z_0-9]+)`, "gi"))) borrados.pol.add(`${x[2]}.${x[1]}`.toLowerCase());
  creados.push({ archivo: a.f, t });
}

for (const lista of repo.values()) lista.sort((x, y) => (x.archivo < y.archivo ? -1 : x.archivo > y.archivo ? 1 : x.pos - y.pos));
const hallazgos = []; // { clave, texto }
const add = (clave, texto) => hallazgos.push({ clave, texto });

// 1. funciones vivas contra la última versión del repo
for (const v of vivas) {
  const n = v.nombre.toLowerCase(), tipos = tiposArgs(v.args);
  const pos = v.def.search(/\n\s*AS\s+\$/);
  const cb = cuerpoDesde(v.def, pos >= 0 ? pos : 0);
  const cuerpoVivo = cb ? cb.cuerpo : v.def;
  const hist = repo.get(n) || [];
  const conFirma = hist.filter((h) => h.tipos === tipos || (h.borrada && h.tipos === null));
  const firma = `${n}(${tipos})`;
  if (!conFirma.length) {
    if (hist.some((h) => !h.borrada)) add(`solo-base:${firma}`, `${firma}: esta firma no está en ninguna migración (hay otras versiones de ${n})`);
    else add(`solo-base:${firma}`, `${firma}: no está en ninguna migración (hecha a mano en la base)`);
    continue;
  }
  const ultima = conFirma[conFirma.length - 1];
  if (ultima.borrada) { add(`borrada-viva:${firma}`, `${firma}: ${ultima.archivo} la borra pero sigue en la base`); continue; }
  if (normFuerte(ultima.cuerpo) === normFuerte(cuerpoVivo)) continue;
  const vieja = [...conFirma].reverse().find((h) => !h.borrada && normFuerte(h.cuerpo) === normFuerte(cuerpoVivo));
  if (vieja) add(`vieja:${firma}`, `${firma}: la base tiene la de ${vieja.archivo}; ${ultima.archivo} nunca se aplicó`);
  else add(`distinta:${firma}`, `${firma}: la base no coincide con ${ultima.archivo} (cambio hecho a mano o migración no aplicada)`);
}
// 2. objetos de migraciones que no están
const cols = new Set(colsRows.map((r) => `${r.t}.${r.c}`.toLowerCase()));
const tablas = new Set(colsRows.map((r) => r.t.toLowerCase()));
const idx = new Set(idxRows.map((r) => r.i.toLowerCase()));
const pols = new Set(polRows.map((r) => `${r.t}.${r.p}`.toLowerCase()));
const funcs = new Set(vivas.map((r) => r.nombre.toLowerCase()));
const trigSet = new Set(trigs.map((r) => `${r.tabla}.${r.nombre}`.toLowerCase()));
for (const { archivo, t } of creados) {
  const falta = (obj) => add(`falta:${archivo}:${obj}`, `${archivo}: falta ${obj}`);
  for (const m of t.matchAll(new RegExp(`create\\s+table\\s+(?:if\\s+not\\s+exists\\s+)?${id}([a-z_0-9]+)`, "gi"))) { const k = m[1].toLowerCase(); if (!tablas.has(k) && !borrados.tabla.has(k)) falta("tabla " + k); }
  for (const m of t.matchAll(new RegExp(`alter\\s+table\\s+(?:if\\s+exists\\s+)?(?:only\\s+)?${id}([a-z_0-9]+)"?([\\s\\S]*?);`, "gi"))) {
    const tab = m[1].toLowerCase();
    for (const c of m[2].matchAll(/add\s+column\s+(?:if\s+not\s+exists\s+)?"?([a-z_0-9]+)/gi)) { const k = `${tab}.${c[1].toLowerCase()}`; if (!cols.has(k) && !borrados.col.has(k) && !borrados.tabla.has(tab)) falta("columna " + k); }
  }
  for (const m of t.matchAll(/create\s+(?:unique\s+)?index\s+(?:concurrently\s+)?(?:if\s+not\s+exists\s+)?"?([a-z_0-9]+)"?\s+on/gi)) { const k = m[1].toLowerCase(); if (!idx.has(k) && !borrados.idx.has(k)) falta("índice " + k); }
  for (const m of t.matchAll(new RegExp(`create\\s+(?:or\\s+replace\\s+)?(?:function|procedure)\\s+${id}([a-z_0-9]+)\\s*\\(`, "gi"))) { const k = m[1].toLowerCase(); if (!funcs.has(k) && !borrados.func.has(k)) falta("función " + k); }
  for (const m of t.matchAll(new RegExp(`create\\s+(?:or\\s+replace\\s+)?(?:constraint\\s+)?trigger\\s+"?([a-z_0-9]+)"?\\s[\\s\\S]*?\\bon\\s+(public\\.|storage\\.)?"?([a-z_0-9]+)`, "gi"))) { if (m[2] === "storage.") continue; const k = `${m[3]}.${m[1]}`.toLowerCase(); if (!trigSet.has(k) && !borrados.trig.has(k)) falta("trigger " + k); }
  for (const m of t.matchAll(new RegExp(`create\\s+policy\\s+"([^"]+)"\\s+on\\s+${id}([a-z_0-9]+)`, "gi"))) { const k = `${m[2]}.${m[1]}`.toLowerCase(); if (!pols.has(k) && !borrados.pol.has(k)) falta("política " + k); }
}
// 3. triggers vivos que ninguna migración crea (sin contar los de cuenta demo, que se crean en un bucle)
const trigRepo = new Set();
for (const { t } of creados) for (const m of t.matchAll(new RegExp(`create\\s+(?:or\\s+replace\\s+)?(?:constraint\\s+)?trigger\\s+"?([a-z_0-9]+)"?\\s[\\s\\S]*?\\bon\\s+${id}([a-z_0-9]+)`, "gi"))) trigRepo.add(`${m[2]}.${m[1]}`.toLowerCase());
for (const t of trigs) {
  const k = `${t.tabla}.${t.nombre}`.toLowerCase();
  if (t.nombre === "trg_bloquear_escritura_cuenta_demo" || trigRepo.has(k)) continue;
  if (/_touch$|_updated(_at)?$|_upd$|actualizado$|_timestamp$/.test(t.nombre)) continue; // sólo sellan la fecha
  add(`trigger-solo-base:${k}`, `${k}: trigger hecho a mano (${(t.def.match(/EXECUTE FUNCTION (\S+)\(/) || [])[1]})`);
  if (t.habilitado === "D") add(`trigger-apagado:${k}`, `${k}: está deshabilitado`);
}
// 4. lo que llama la app
const porNombre = new Map();
for (const f of vivas) {
  const params = partirArgs(f.args).map((a) => a.trim().replace(/^(inout|in|out|variadic)\s+/i, "").split(/\s+/)[0].toLowerCase());
  if (!porNombre.has(f.nombre)) porNombre.set(f.nombre, []);
  porNombre.get(f.nombre).push(params);
}
const fuentes = [];
(function rec(d) { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) { if (e.name !== "node_modules") rec(p); } else if (/\.(jsx?|mjs|ts|tsx)$/.test(e.name) && !/\.test\./.test(e.name)) fuentes.push(p); } })(path.join(raiz, "src"));
(function rec(d) { if (!fs.existsSync(d)) return; for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) rec(p); else if (/\.ts$/.test(e.name)) fuentes.push(p); } })(path.join(raiz, "supabase/functions"));
for (const a of fuentes) {
  const t = fs.readFileSync(a, "utf8");
  const rel = path.relative(raiz, a).replace(/\\/g, "/");
  for (const m of t.matchAll(/\.rpc\(\s*["'`]([a-z_0-9]+)["'`]\s*(?:,\s*\{)?/g)) {
    const n = m[1];
    if (!porNombre.has(n)) { add(`app-rpc:${n}:${rel}`, `${rel} llama a ${n}, que no existe en la base`); continue; }
    if (!m[0].endsWith("{")) continue;
    let i = m.index + m[0].length, prof = 1, cuerpo = "";
    while (i < t.length && prof > 0) { const ch = t[i]; if (ch === "{") prof++; if (ch === "}") prof--; if (prof > 0) cuerpo += prof === 1 ? ch : " "; i++; }
    if (/\.\.\./.test(cuerpo)) continue;
    const claves = [...cuerpo.matchAll(/(?:^|[,{\s])(p_[a-z_0-9]+)\s*(?=[:,}\n]|$)/g)].map((x) => x[1].toLowerCase());
    if (!claves.length) continue;
    if (!porNombre.get(n).some((params) => claves.every((k) => params.includes(k))))
      add(`app-param:${n}(${claves.join(",")}):${rel}`, `${rel} llama a ${n} con ${claves.filter((k) => !porNombre.get(n).some((p) => p.includes(k))).join(", ")}, que la base no tiene: siempre da error`);
  }
  for (const m of t.matchAll(/\.from\(\s*["'`]([a-z_0-9]+)["'`]\s*\)/g)) {
    if (/storage\s*$/.test(t.slice(Math.max(0, m.index - 40), m.index))) continue; // depósito de archivos, no tabla
    m[2] = m[1];
    if (!tablas.has(m[2])) add(`app-tabla:${m[2]}:${rel}`, `${rel} usa la tabla o vista ${m[2]}, que no existe`);
  }
}

// ── salida ──
const unicos = new Map(hallazgos.map((h) => [h.clave, h]));
const nuevos = [...unicos.values()].filter((h) => !(h.clave in conocidos));
const viejos = [...unicos.values()].filter((h) => h.clave in conocidos);
const sobran = Object.keys(conocidos).filter((k) => !unicos.has(k));
if (process.argv.includes("--json")) { console.log(JSON.stringify({ nuevos, conocidos: viejos.length, resueltos: sobran }, null, 1)); }
else {
  console.log(`Funciones en producción: ${vivas.length}. Triggers: ${trigs.length}.`);
  console.log(`\nNUEVO (sin revisar): ${nuevos.length}`);
  for (const h of nuevos) console.log("  - " + h.texto + `   [${h.clave}]`);
  console.log(`\nYa revisado (conocidos.json): ${viejos.length}`);
  if (sobran.length) { console.log(`\nYa no aparecen (se pueden sacar de conocidos.json): ${sobran.length}`); for (const k of sobran) console.log("  - " + k); }
}
process.exit(nuevos.length ? 1 : 0);
