// Arma la carpeta lista para empaquetar: copia app/ a build/ y pone el link de la TV.
// El token no va al repo: se lee de token.local (ignorado por git).
// Uso: node tools/tv-samsung/armar.mjs [https://klasea-stock.vercel.app]
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const aqui = dirname(fileURLToPath(import.meta.url));
const sitio = (process.argv[2] || "https://klasea-stock.vercel.app").replace(/\/$/, "");
const archivoToken = join(aqui, "token.local");
if (!existsSync(archivoToken)) throw new Error("Falta tools/tv-samsung/token.local con el token de la TV.");
const token = readFileSync(archivoToken, "utf8").trim();
const salida = join(aqui, "build");
rmSync(salida, { recursive: true, force: true });
mkdirSync(salida);
for (const f of ["config.xml", "icon.png"]) cpSync(join(aqui, "app", f), join(salida, f));
const html = readFileSync(join(aqui, "app", "index.plantilla.html"), "utf8").replace("__URL_TV__", `${sitio}/tv/${token}`);
writeFileSync(join(salida, "index.html"), html);
console.log(`Listo: ${salida} (abre ${sitio}/tv/…)`);
