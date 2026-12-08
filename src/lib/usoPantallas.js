// Uso de pantallas: qué abre cada persona (tabla uso_pantallas, 08/12/2026).
// Sirve para decidir qué compactar u ocultar con datos, no a ojo.

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** La ruta sin ids ni tokens, para que /sobrantes-obra/<id> cuente como una sola pantalla. */
export function normalizarRuta(pathname = "/") {
  const partes = String(pathname || "/").split("/").filter(Boolean).map((parte) => {
    if (UUID.test(parte)) return ":id";
    if (/^\d+$/.test(parte)) return ":n";
    if (parte.length >= 16 && /\d/.test(parte) && /^[\w-]+$/.test(parte)) return ":token";
    return parte.toLowerCase();
  });
  return `/${partes.join("/")}`.slice(0, 120);
}

/** La pestaña elegida por URL (?tab=Stock); vacío si la pantalla no tiene. */
export function tabDeBusqueda(search = "") {
  try {
    return String(new URLSearchParams(search).get("tab") || "").trim().slice(0, 60);
  } catch {
    return "";
  }
}
