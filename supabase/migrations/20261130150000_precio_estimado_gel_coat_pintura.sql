-- Gel coat Pintura no tenía precio y trababa "Confirmar compra" en los
-- pedidos de Laminación. Se compra a ADS en balde de 20 (Ezequiel, 30/11/2026),
-- pero ADS no publica precios y no hay factura cargada: es un ESTIMADO, por
-- eso va sin proveedor y el origen queda en `fuente`.
--   Planilla "Costos K37 ENERO2026": gelcoat en balde de 20 kg, Plaquimet/ADS,
--   USD 6,60/kg con IVA.
--   Mercado Libre (30/11/2026): gelcoat isoftálico, balde de 25 kg, $266.844
--   con IVA, unos USD 6,57/kg al oficial de $1.625. Coincide.
--   Sin IVA (÷ 1,21): USD 5,45/kg → USD 109 el balde.
-- Para comparar: la cotización de Plaquimet del 03/09 da el BRITEC 2000B a
-- USD 3,50/kg sin IVA (USD 70 el balde). Cuando llegue la factura de ADS hay
-- que borrar esta fila, no sólo sumar la nueva (el costo usa la más nueva).

insert into public.materiales_secundarios_precios (
  catalogo, material_id, proveedor, precio_base, moneda, unidad_precio,
  factor_unidad_matriz, precio_unidad_matriz, incluye_iva, fecha, fuente, notas
)
values
  ('laminacion', 'bea520a1-8cca-42b4-a3dc-3111d01a687a', null,
   109, 'USD', 'balde', 1, 109, false, date '2026-11-30',
   'Estimado: gelcoat en balde de 20 kg · 30/11/2026',
   'Se compra a ADS. Estimado con la planilla Costos K37 enero 2026 (USD 6,60/kg con IVA) y Mercado Libre del 30/11/2026; sin IVA (÷1,21). Reemplazar por la factura de ADS.')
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
