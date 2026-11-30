import { normalizeUnidadMedida } from "../materiales/api";

export const importeCompraValido = (value) => value !== "" && value != null && Number.isFinite(Number(value)) && Number(value) >= 0.01;

export const centavosCompra = (value) => Math.round(Number(value) * (1 + Number.EPSILON) * 100);

/**
 * Lee un importe escrito a mano como se escribe acá: "450.000,50", "450000,5",
 * "1.500" (mil quinientos) o "604338.8". Con un campo numérico del navegador,
 * "450.000,50" quedaba en 450 pesos y la coma a veces vaciaba el campo, y así
 * no dejaba confirmar la compra. Devuelve "" si no es un número.
 */
export function leerImporte(texto) {
  const limpio = String(texto ?? "").replace(/[\s$]/g, "");
  if (!limpio) return "";
  let normal;
  if (limpio.includes(",")) {
    if (limpio.indexOf(",") !== limpio.lastIndexOf(",")) return "";
    normal = limpio.replace(/\./g, "").replace(",", ".");
  } else if (/^\d{1,3}(\.\d{3})+$/.test(limpio)) {
    normal = limpio.replace(/\./g, ""); // sólo puntos de miles
  } else {
    normal = limpio;
  }
  if (!/^\d+(\.\d+)?$/.test(normal)) return "";
  return Number(normal);
}

/** Importe para mostrar en un campo editable: "604.338,80". Sin Intl a propósito. */
export function mostrarImporte(valor) {
  if (valor === "" || valor == null || !Number.isFinite(Number(valor))) return "";
  const [entero, decimales] = (Math.round(Number(valor) * 100) / 100).toFixed(2).split(".");
  const miles = entero.replace(/\B(?=(\d{3})+(?!\d))/g, ".");
  return decimales === "00" ? miles : `${miles},${decimales}`;
}

export function importeGuardadoCompra(request, item, cantidadItems) {
  if (importeCompraValido(item.actual_amount)) return item.actual_amount;
  if (cantidadItems === 1 && !request.itemized_costs && importeCompraValido(request.actual_amount)) return request.actual_amount;
  return "";
}

function medidaDeCompra(item) {
  const cantidad = String(item.quantity ?? "").trim().match(/^(\d+(?:[.,]\d+)?)(?:\s*([\p{L}][\p{L}\p{N} .]*))?$/u);
  if (!cantidad) return null;
  const numero = Number(cantidad[1].replace(",", "."));
  const unidad = normalizeUnidadMedida(item.unit, "");
  const sufijo = normalizeUnidadMedida(cantidad[2], "");
  if (!Number.isFinite(numero) || numero <= 0 || (unidad && sufijo && unidad !== sufijo)) return null;
  return { cantidad: numero, unidad: sufijo || unidad || "unidad" };
}

function claveMaterial(item) {
  return `${item.catalog_source || "panol"}:${item.material_id}`;
}

// Laminación y Maderas no tienen precio en el catálogo del pañol: lo tienen en
// materiales_secundarios_precios, cuyo catálogo de maderas se llama "maderas".
export const CATALOGO_SECUNDARIO = { laminacion: "laminacion", madera: "maderas" };

/**
 * `productos`: catálogo del pañol ({ id, precio_unitario, moneda, unidad_medida }).
 * `secundarios`: precios de Laminación y Maderas por `${catalog_source}:${material_id}`,
 * con la misma forma, para que el catálogo de los tres circuitos se lea igual.
 */
export function referenciasCompra(items, historial, productos, secundarios = new Map()) {
  const ultimoPorUnidad = new Map();
  for (const item of historial) {
    const medida = medidaDeCompra(item);
    if (!medida || !importeCompraValido(item.actual_amount)) continue;
    const clave = `${claveMaterial(item)}:${medida.unidad}`;
    if (!ultimoPorUnidad.has(clave)) ultimoPorUnidad.set(clave, Number(item.actual_amount) / medida.cantidad);
  }

  const catalogo = new Map(productos.map((producto) => [producto.id, producto]));
  const referencias = {};
  for (const item of items) {
    const medida = medidaDeCompra(item);
    if (!medida) continue;
    const { cantidad, unidad } = medida;
    const anterior = ultimoPorUnidad.get(`${claveMaterial(item)}:${unidad}`);
    if (anterior) {
      referencias[item.id] = { precio: anterior, moneda: "ARS", cantidad, unidad, origen: "Última compra" };
      continue;
    }

    const producto = CATALOGO_SECUNDARIO[item.catalog_source]
      ? secundarios.get(claveMaterial(item))
      : (!item.catalog_source || item.catalog_source === "panol") && catalogo.get(item.material_id);
    const precio = Number(producto?.precio_unitario);
    const moneda = producto?.moneda || "ARS";
    if (precio > 0 && Number.isFinite(precio) && ["ARS", "USD"].includes(moneda)
      && normalizeUnidadMedida(producto.unidad_medida) === unidad) {
      const origen = item.catalog_source === "laminacion" ? "Precio de Laminación"
        : item.catalog_source === "madera" ? "Precio de Maderas" : "Catálogo";
      referencias[item.id] = { precio, moneda, cantidad, unidad, origen };
    }
  }
  return referencias;
}

export function importeDeReferencia(referencia, cotizacion) {
  if (!referencia) return "";
  const cambio = referencia.moneda === "USD" ? Number(cotizacion?.venta) : 1;
  const importe = centavosCompra(referencia.precio * referencia.cantidad * cambio) / 100;
  return importeCompraValido(importe) ? importe : "";
}
