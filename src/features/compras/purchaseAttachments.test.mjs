import test from "node:test";
import assert from "node:assert/strict";
import { normalizePurchaseRequestAttachments } from "./purchaseAttachments.js";

const jpeg = "https://example.test/storage/v1/object/public/purchase-request-photos/wa-1.jpeg";
const png = "https://example.test/storage/v1/object/sign/purchase-request-photos/wa-2.PNG?token=abc";

test("muestra como foto el JPEG de un pedido de WhatsApp guardado sin metadatos", () => {
  assert.deepEqual(normalizePurchaseRequestAttachments({ source: "whatsapp", attachments: [], photo_url: jpeg, photo_urls: [jpeg] }), [
    { url: jpeg, name: "Foto de WhatsApp.jpeg", type: "image/jpeg", path: "", size: 0 },
  ]);
});

test("recupera la galería junto a los archivos del pedido sin duplicar fotos", () => {
  const plano = { url: "https://example.test/plano.pdf", name: "Plano.pdf", type: "application/pdf", path: "", size: 40 };
  const foto = { url: jpeg, name: "Producto.jpeg", type: "image/jpeg", path: "", size: 1234 };
  const request = { source: "whatsapp", attachments: [plano, foto], photo_urls: [jpeg, png, jpeg] };
  assert.deepEqual(normalizePurchaseRequestAttachments(request), [plano, foto, {
    url: png, name: "Foto de WhatsApp 2.png", type: "image/png", path: "", size: 0,
  }]);
});

test("reconoce el tipo por la ruta cuando el nombre genérico no trae extensión", () => {
  const request = { attachments: [{ url: jpeg, name: "Adjunto del pedido", type: "application/octet-stream" }] };
  assert.equal(normalizePurchaseRequestAttachments(request)[0].type, "image/jpeg");
  const [legacy] = normalizePurchaseRequestAttachments({ photo_url: jpeg.replace(".jpeg", ""), photo_path: "archivo.webp" });
  assert.equal(legacy.type, "image/webp");
});

test("un adjunto sin imagen identificable sigue disponible como archivo", () => {
  const url = "https://example.test/plano.dxf?nombre=plano.png";
  assert.deepEqual(normalizePurchaseRequestAttachments({ photo_url: url }), [
    { url, name: "Adjunto del pedido", type: "application/octet-stream", path: "", size: 0 },
  ]);
});
