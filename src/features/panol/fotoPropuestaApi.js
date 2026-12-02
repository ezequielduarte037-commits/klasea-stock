import { supabase } from "@/supabaseClient";
import { prepararFotoHoja } from "@/features/consumibles/solicitudes/fotoHoja";

const bucket = supabase.storage.from("panol-materiales");
const extensiones = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
const rutaFoto = /^propuestas\/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\.(?:jpg|png|webp)$/;

export function urlFotoPropuesta(path) {
  return rutaFoto.test(path || "") ? bucket.getPublicUrl(path).data.publicUrl : "";
}

export async function subirFotoPropuesta(archivo) {
  if (!archivo.type.startsWith("image/") || archivo.type === "image/svg+xml") {
    throw new Error("Elegí una foto JPG, PNG o WebP.");
  }
  const foto = await prepararFotoHoja(archivo);
  const ext = extensiones[foto.type];
  if (!ext) throw new Error("El navegador no pudo leer la foto. Probá con JPG, PNG o WebP.");
  if (foto.size > 12 * 1024 * 1024) throw new Error("Elegí una foto de hasta 12 MB.");
  const path = `propuestas/${crypto.randomUUID()}.${ext}`;
  const { error } = await bucket.upload(path, foto, { contentType: foto.type, upsert: false });
  if (error) throw error;
  return path;
}

// Sólo se descartan archivos de cargas canceladas antes de adjuntarlos.
export function descartarCargaDeFoto(path) {
  if (rutaFoto.test(path)) return bucket.remove([path]);
}
