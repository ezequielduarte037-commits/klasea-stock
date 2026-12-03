import { CSS_PAPEL, FUENTES_PAPEL, MARCA_PAPEL, fechaRotulo } from "@/lib/impresionKlasea";
import { ESTADOS, dm, etiquetaLinea } from "./pizarra";

// Pizarra de Compras en papel, para el corcho: A4 apaisado. Primero la agenda
// (qué pedir esta semana, la próxima y lo que está por llegar), después una
// tabla por línea con los barcos en filas y los proveedores y rubros en
// columnas. Los casilleros pendientes llevan un cuadradito para tildar a mano.

function esc(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function textoCelda(c) {
  if (!c?.aplica) return { clase: "na", html: "" };
  if (ESTADOS[c.clave]) {
    const e = ESTADOS[c.clave];
    const marca = { cotizando: "◐", pedido: "●", recibido: "✓", no_va: "—" }[c.clave];
    const extra = c.clave === "pedido" || c.clave === "cotizando"
      ? (c.llegada ? `llega ${dm(c.llegada)}` : c.estado?.fecha_pedido ? `el ${dm(c.estado.fecha_pedido)}` : "")
      : c.clave === "recibido" && c.estado?.fecha_llegada ? dm(c.estado.fecha_llegada) : "";
    return {
      clase: `e-${c.clave}${c.llegadaVencida ? " tarde" : ""}`,
      html: `<b>${marca} ${esc(e.corto)}</b>${extra ? `<small>${esc(extra)}</small>` : ""}`,
    };
  }
  if (c.clave === "sin_regla" || c.clave === "sin_desmolde") return { clase: "vacio", html: `<span class="caja"></span>` };
  if (c.clave === "confirmar") return { clase: "confirmar", html: `<span class="caja"></span><b>${dm(c.fecha)}</b><small>¿está?</small>` };
  return {
    clase: `p-${c.clave}`,
    html: `<span class="caja"></span><b>${dm(c.fecha)}</b>${c.clave === "vencido" ? "<small>vencido</small>" : ""}`,
  };
}

export function imprimirPizarra({ grupos, columnas, celdaDe, agenda, filtro = "" }) {
  const hoy = new Date();

  const agendaHtml = agenda.map((carril) => `
    <div class="carril ${carril.clave}">
      <div class="carril-cab"><span>${esc(carril.label)}</span><span class="n">${carril.total}</span></div>
      ${carril.grupos.length ? carril.grupos.map((g) => `
        <div class="grupo">
          <div class="grupo-nom">${esc(g.columna.nombre)}</div>
          <div class="barcos">${g.barcos.map((x) => {
            const f = carril.clave === "recibir" ? (x.c.llegada ? `llega ${dm(x.c.llegada)}` : ESTADOS[x.c.clave]?.label || "") : dm(x.c.fecha);
            return `<div class="barco"><span class="caja"></span><b>${esc(x.obra.codigo)}</b><span>${esc(f)}</span></div>`;
          }).join("")}</div>
        </div>
      `).join("") : `<div class="nada">Nada</div>`}
    </div>
  `).join("");

  const tablasHtml = grupos.map(({ linea, obras }) => {
    const cols = columnas.filter((col) => obras.some((o) => celdaDe(o, col)?.aplica));
    if (!cols.length) return "";
    return `
      <section class="linea">
        <h2 class="kp-seccion">${esc(etiquetaLinea(linea))} <span class="kp-cuenta">${obras.length} ${obras.length === 1 ? "barco" : "barcos"}</span></h2>
        <table class="grilla">
          <colgroup><col class="c-barco"><col class="c-desm">${cols.map(() => "<col>").join("")}</colgroup>
          <thead>
            <tr>
              <th>Barco</th><th>Desmolde</th>
              ${cols.map((col) => `<th title="${esc(col.nombre)}">${esc(col.corto || col.nombre)}</th>`).join("")}
            </tr>
          </thead>
          <tbody>
            ${obras.map((o) => `
              <tr>
                <td class="barco-cel">${esc(o.codigo)}</td>
                <td class="desm-cel">${o.desmolde ? dm(o.desmolde) : "—"}${o.desmolde && !o.desmoldeReal ? "<small>est.</small>" : ""}</td>
                ${cols.map((col) => {
                  const t = textoCelda(celdaDe(o, col));
                  return `<td class="cel ${t.clase}">${t.html}</td>`;
                }).join("")}
              </tr>
            `).join("")}
          </tbody>
        </table>
      </section>
    `;
  }).join("");

  const html = `<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Pizarra de compras · ${fechaRotulo(hoy)}</title>
${FUENTES_PAPEL}
<style>
  ${CSS_PAPEL}
  .kp-hoja{max-width:297mm;padding:12mm 12mm 10mm}
  .kp-botonera{max-width:297mm}
  .kp-titulo{font-size:34px}
  .kp-eyebrow{margin-top:22px}
    .caja{display:inline-block;width:9px;height:9px;border:1px solid var(--kp-tinta);border-radius:1px;flex-shrink:0;vertical-align:-1px}

  .agenda{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:0;margin-top:18px;border-top:1px solid var(--kp-tinta)}
  .carril{padding:8px 10px 10px;border-left:1px solid var(--kp-pelo);min-width:0}
  .carril:first-child{border-left:0;padding-left:0}
  .carril-cab{display:flex;justify-content:space-between;align-items:baseline;font-size:9px;font-weight:500;letter-spacing:.2em;text-transform:uppercase;padding-bottom:6px;border-bottom:1px solid var(--kp-pelo)}
  .carril-cab .n{font-size:18px;font-weight:300;letter-spacing:0}
  .carril.atrasado .carril-cab{color:var(--kp-rojo)}
  .grupo{padding:6px 0 4px;border-bottom:1px solid var(--kp-niebla);break-inside:avoid}
  .grupo-nom{font-size:11px;font-weight:600;margin-bottom:2px}
  .barcos{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));column-gap:10px}
  .barco{display:flex;align-items:center;gap:5px;font-size:10px;line-height:1.6;min-width:0;white-space:nowrap}
  .barco b{font-weight:500;font-variant-numeric:tabular-nums}
  .barco span:last-child{margin-left:auto;color:var(--kp-gris);font-variant-numeric:tabular-nums}
  .carril.atrasado .barco span:last-child{color:var(--kp-rojo)}
  .nada{font-size:10px;color:var(--kp-gris-suave);padding-top:6px}

  .linea{margin-top:4px;break-inside:avoid;page-break-inside:avoid}
  .grilla{width:100%;border-collapse:collapse;table-layout:fixed}
  .grilla col.c-barco{width:21mm}
  .grilla col.c-desm{width:15mm}
  .grilla th{padding:5px 3px 6px;font-size:7.5px;font-weight:500;letter-spacing:.06em;text-transform:uppercase;text-align:center;color:var(--kp-tinta);border-bottom:1px solid var(--kp-tinta);vertical-align:bottom;overflow-wrap:anywhere;line-height:1.2}
  .grilla th:first-child,.grilla th:nth-child(2){text-align:left}
  .grilla td{height:10.5mm;padding:3px 3px;border-bottom:1px solid var(--kp-pelo);border-left:1px solid var(--kp-niebla);text-align:center;vertical-align:middle;font-variant-numeric:tabular-nums}
  .grilla td.barco-cel{border-left:0;text-align:left;font-size:12px;font-weight:500}
  .grilla td.desm-cel{text-align:left;font-size:10px;color:var(--kp-gris)}
  .grilla td small{display:block;font-size:7px;letter-spacing:.08em;text-transform:uppercase;color:var(--kp-gris);margin-top:1px}
  .cel{font-size:10px}
  .cel b{font-weight:500}
  .cel .caja{margin-right:4px}
  .cel.na{background:repeating-linear-gradient(135deg,transparent 0 4px,var(--kp-niebla) 4px 5px)}
  .cel.p-vencido{background:#fbeaea}
  .cel.p-vencido b,.cel.p-vencido small{color:var(--kp-rojo)}
  .cel.p-ya{background:#efeff3}
  .cel.p-ya b{font-weight:600}
  .cel.p-tiempo b,.cel.confirmar b{color:var(--kp-gris)}
  .cel.e-pedido{background:#f3f1ee}
  .cel.e-recibido b{color:var(--kp-gris)}
  .cel.e-no_va b{color:var(--kp-gris-suave);font-weight:400}
  .cel.tarde small{color:var(--kp-rojo)}

  .leyenda{display:flex;flex-wrap:wrap;gap:6px 18px;margin-top:14px;font-size:9px;color:var(--kp-gris)}
  .leyenda span{display:inline-flex;align-items:center;gap:6px}
  .leyenda i{display:inline-block;width:12px;height:9px;border:1px solid var(--kp-pelo)}

  @page{size:A4 landscape;margin:9mm 10mm}
  @media print{
    .kp-hoja{padding:0}
    .agenda-hoja{break-after:page;page-break-after:always}
    .grilla thead{display:table-header-group}
    .grilla tr{break-inside:avoid;page-break-inside:avoid}
  }
</style>
</head>
<body>
  <div class="kp-botonera">
    <button type="button" class="kp-boton primario" onclick="window.print()">Imprimir</button>
    <button type="button" class="kp-boton" onclick="window.close()">Cerrar</button>
  </div>
  <div class="kp-hoja">
    <div class="agenda-hoja">
      <header class="kp-barra"><span class="kp-rotulo">Klase A · Compras</span>${MARCA_PAPEL}<span class="kp-rotulo">${fechaRotulo(hoy)}</span></header>
      <p class="kp-eyebrow">Pizarra de compras${filtro ? ` · ${esc(filtro)}` : ""}</p>
      <h1 class="kp-titulo">Qué pedir y a quién</h1>
      <div class="agenda">${agendaHtml}</div>
    </div>
    ${tablasHtml}
    <div class="leyenda">
      <span><i style="background:#fbeaea"></i>Vencido</span>
      <span><i style="background:#efeff3"></i>Pedir en las próximas 2 semanas</span>
      <span>◐ Cotizando</span><span>● Pedido</span><span>✓ Recibido</span><span>— No va</span>
      <span><i style="background:repeating-linear-gradient(135deg,transparent 0 3px,#edeff1 3px 4px)"></i>No corresponde a la línea</span>
      <span>La fecha es la de pedir: desmolde + semanas de cada proveedor o rubro</span>
    </div>
    <footer class="kp-pie"><span>Klase A · Pizarra de compras</span><span>${fechaRotulo(hoy)}</span></footer>
  </div>
</body>
</html>`;

  const w = window.open("", "_blank");
  if (!w) return false;
  w.document.open();
  w.document.write(html);
  w.document.close();
  return true;
}
