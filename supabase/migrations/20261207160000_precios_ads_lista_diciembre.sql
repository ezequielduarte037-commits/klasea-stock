-- Lista de precios de ADS del 07/12/2026 (dirigida a All Built), que pasó
-- Ezequiel. Todo en USD por kg. Se toma SIN IVA, como toda lista de proveedor
-- a empresa; la lista no lo aclara.
--
-- Va a la lista de Laminación (materiales_secundarios_precios). La lista de
-- Laminación cuenta gel coats y PQ7 por envase ("unidad"), así que el precio por
-- kg se multiplica por los kilos del envase, igual que los Britec de Plaquimet:
--   GELCOAT BLANCO PREMIUM PINTURA ISOFTALICO  7,14  → Gel coat Pintura, balde de 20 kg
--   GELCOAT BLANCO PREMIUM ISOFTALICO          6,49  → Gel coat blanco iso premium, balde de 20 kg
--   MASILLA PQ7                                6,40  → PQ7, envase de 17 kg (como el precio de Compras del 07/09)
--   CA-TALCO T3                                0,50  → TALCO, por kg
-- Sin ficha en Laminación, no se cargan: gelcoat matricero verde (8,16) y
-- naranja (8,84), y los ARVE para modelos M600 (7,55), F600 (7,00) y T600 (15,90).
--
-- El gel coat Pintura tenía un precio ESTIMADO del 30/11 (USD 109 el balde) que
-- había que borrar cuando llegara el de ADS: se borra.

begin;

insert into public.materiales_secundarios_precios (
  catalogo, material_id, proveedor, precio_base, moneda, unidad_precio,
  factor_unidad_matriz, precio_unidad_matriz, incluye_iva, fecha, fuente, notas
)
values
  ('laminacion', 'bea520a1-8cca-42b4-a3dc-3111d01a687a', 'ADS',
   7.14, 'USD', 'kg', 20, round(20 * 7.14, 4), false, date '2026-12-07',
   'Lista de precios ADS 07/12/2026',
   'GELCOAT BLANCO PREMIUM PINTURA ISOFTALICO, USD 7,14/kg; balde de 20 kg.'),
  ('laminacion', '97d5c3cf-cfad-4ef1-8a5c-8a9e04c340cb', 'ADS',
   6.49, 'USD', 'kg', 20, round(20 * 6.49, 4), false, date '2026-12-07',
   'Lista de precios ADS 07/12/2026',
   'GELCOAT BLANCO PREMIUM ISOFTALICO, USD 6,49/kg; balde de 20 kg.'),
  ('laminacion', '863eb63f-663a-4881-91c4-12121ad3fa52', 'ADS',
   6.40, 'USD', 'kg', 17, round(17 * 6.40, 4), false, date '2026-12-07',
   'Lista de precios ADS 07/12/2026',
   'MASILLA PQ7, USD 6,40/kg; envase de 17 kg.'),
  ('laminacion', 'c5128caa-51bb-4a62-b35a-864c4dd9faf0', 'ADS',
   0.50, 'USD', 'kg', 1, 0.50, false, date '2026-12-07',
   'Lista de precios ADS 07/12/2026',
   'CA-TALCO T3, USD 0,50/kg.')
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

delete from public.materiales_secundarios_precios
 where catalogo = 'laminacion'
   and material_id = 'bea520a1-8cca-42b4-a3dc-3111d01a687a'
   and fuente = 'Estimado: gelcoat en balde de 20 kg · 30/11/2026';

commit;
