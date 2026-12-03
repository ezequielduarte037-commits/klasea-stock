-- Proveedor elegido por Compras (03/12/2026, pedido de Ezequiel).
--
-- Un producto tiene un proveedor principal (donde se compra hoy) y
-- alternativos (los otros que también lo venden: panol_material_proveedores y
-- los que cotizaron en panol_precios). Hasta ahora el principal que muestra la
-- lista de la obra salía del ÚLTIMO PRECIO cargado: el malacate del K37 tenía
-- un precio de Baron de septiembre y figuraba Baron aunque se compre en
-- Trimer, y quedó afuera del pedido a Trimer.
--
-- Cuando Compras pasa un producto a otro proveedor ("Comprar en…" de la lista
-- de la obra) se graba acá cuándo. Mientras no haya un precio más nuevo, manda
-- esa elección; el proveedor anterior queda como alternativo.
begin;
set local lock_timeout = '5s';

alter table public.panol_materiales
  add column if not exists proveedor_elegido_at timestamptz;

comment on column public.panol_materiales.proveedor_elegido_at is
  'Cuándo Compras eligió el proveedor de la ficha como principal. Gana sobre el proveedor del último precio si es más nuevo que ese precio.';

commit;
