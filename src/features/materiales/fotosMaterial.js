function varianteNormalizada(value) {
  return String(value ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().trim().replace(/\s+/g, " ");
}

export function materialVariantImageUrl(material, variante) {
  const selected = varianteNormalizada(variante);
  if (!selected) return "";
  const prices = material?.variantes_precios;
  if (!prices || typeof prices !== "object" || Array.isArray(prices)) return "";
  const match = Object.entries(prices).find(([name]) => varianteNormalizada(name) === selected);
  return String(match?.[1]?.imagen_url || match?.[1]?.imagenUrl || "").trim();
}

export function urlsDeFoto(...values) {
  const urls = new Set();
  for (const value of values) {
    const source = String(value ?? "").trim();
    if (!/^https?:\/\//i.test(source)) continue;
    let url;
    try { url = new URL(source); } catch { continue; }
    if (!["https:", "http:"].includes(url.protocol)) continue;
    if (/\.(dxf|dwg|pdf|3dm|step|stp|xlsx?|docx?|zip|rar)$/i.test(url.pathname)) continue;
    urls.add(source);
  }
  return [...urls];
}

export function fotosDeMaterial(material) {
  return urlsDeFoto(material?.imagen_url, ...(material?.imagenes || []).map((foto) => foto.url));
}
