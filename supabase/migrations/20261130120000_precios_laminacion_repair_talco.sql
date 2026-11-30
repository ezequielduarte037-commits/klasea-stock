-- Repair y Talco no tenían precio y trababan "Confirmar compra" en los
-- pedidos de Laminación. Salen de la planilla "Costos K37 ENERO2026" del
-- Drive (lista de laminación), que trae los precios con IVA: se guardan sin
-- IVA (÷ 1,21), igual que los informados por Compras el 07/09.
--   Britec Repair · Plaquimet · lata de 4 kg · USD 7,50/kg con IVA
--   Talco industrial · ADS · bolsa de 25 kg · USD 0,52/kg con IVA
-- La lista de laminación cuenta Repair por lata ("unidad") y Talco por kg.
-- Gel coat Pintura queda sin precio: no figura en ningún papel y no se sabe
-- de cuántos kilos es el envase.

insert into public.materiales_secundarios_precios (
  catalogo, material_id, proveedor, precio_base, moneda, unidad_precio,
  factor_unidad_matriz, precio_unidad_matriz, incluye_iva, fecha, fuente, notas
)
values
  ('laminacion', '6843da6b-6d71-4b9e-a294-887e4086b9d0', 'Plaquimet',
   round(7.50 / 1.21, 4), 'USD', 'kg', 4, round(4 * 7.50 / 1.21, 4), false, date '2026-01-01',
   'Costos K37 enero 2026 (Drive)',
   'Britec Repair, lata de 4 kg a USD 7,50/kg con IVA; convertido a sin IVA (÷1,21).'),
  ('laminacion', 'c5128caa-51bb-4a62-b35a-864c4dd9faf0', 'ADS',
   round(0.52 / 1.21, 4), 'USD', 'kg', 1, round(0.52 / 1.21, 4), false, date '2026-01-01',
   'Costos K37 enero 2026 (Drive)',
   'Talco industrial, bolsa de 25 kg a USD 0,52/kg con IVA; convertido a sin IVA (÷1,21).')
on conflict (catalogo, material_id, fuente) do update set
  proveedor = excluded.proveedor,
  precio_base = excluded.precio_base,
  moneda = excluded.moneda,
  unidad_precio = excluded.unidad_precio,
  factor_unidad_matriz = excluded.factor_unidad_matriz,
  precio_unidad_matriz = excluded.precio_unidad_matriz,
  incluye_iva = excluded.incluye_iva,
  fecha = excluded.fecha,
  notas = excluded.notas;
