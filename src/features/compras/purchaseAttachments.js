const GENERIC_TYPE = "application/octet-stream";
const IMAGE_TYPES = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  webp: "image/webp",
  gif: "image/gif",
  bmp: "image/bmp",
  avif: "image/avif",
};

function imageExtension(...sources) {
  for (const source of sources) {
    const ext = String(source || "").split(/[?#]/, 1)[0].match(/\.([a-z]+)$/i)?.[1].toLowerCase();
    if (ext && Object.hasOwn(IMAGE_TYPES, ext)) return ext;
  }
  return "";
}

export function normalizeAttachmentEntries(value) {
  let entries = value;
  if (typeof entries === "string") {
    try { entries = JSON.parse(entries); }
    catch { return []; }
  }
  if (!Array.isArray(entries)) return [];

  return entries
    .filter((item) => item && typeof item.url === "string" && /^https?:\/\//i.test(item.url))
    .map((item) => {
      const path = String(item.path || "");
      const name = String(item.name || "Archivo adjunto");
      const type = String(item.type || "").trim();
      const ext = imageExtension(name, path, item.url);
      return {
        url: item.url,
        path,
        name,
        type: type && type.toLowerCase() !== GENERIC_TYPE ? type : IMAGE_TYPES[ext] || GENERIC_TYPE,
        size: Number(item.size) || 0,
      };
    });
}

export function normalizePurchaseRequestAttachments(request = {}) {
  const attachments = new Map(normalizeAttachmentEntries(request.attachments).map((item) => [item.url, item]));

  // El bot guarda las fotos del pedido en photo_urls, sin nombre ni MIME.
  const gallery = Array.isArray(request.photo_urls) && request.photo_urls.length
    ? request.photo_urls
    : [request.photo_url];
  const urls = [...new Set(gallery.filter((url) => typeof url === "string" && /^https?:\/\//i.test(url)))];
  for (const [index, url] of urls.entries()) {
    if (attachments.has(url)) continue;
    const path = url === request.photo_url || (index === 0 && !request.photo_url) ? String(request.photo_path || "") : "";
    const ext = imageExtension(path, url);
    const suffix = urls.length > 1 ? ` ${index + 1}` : "";
    const photoLabel = request.source === "whatsapp" ? "Foto de WhatsApp" : "Foto del pedido";
    const fileLabel = suffix ? `Adjunto${suffix}` : "Adjunto del pedido";
    attachments.set(url, {
      url,
      path,
      name: ext ? `${photoLabel}${suffix}.${ext}` : fileLabel,
      type: IMAGE_TYPES[ext] || GENERIC_TYPE,
      size: 0,
    });
  }
  return [...attachments.values()];
}
