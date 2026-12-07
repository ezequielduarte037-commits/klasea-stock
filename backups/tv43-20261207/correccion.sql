-- Corrección del stock de TV 43" del 07/12/2026 (pedido de Ezequiel: en el
-- estante hay 2, una para 55-4 y otra para 55-5). Respaldo en antes.json.
select set_config('app.audit_origin', 'regularizacion_tv43_20261207', true);
select set_config('app.audit_note', 'Corrección stock TV 43" 07/12/2026: se deshace la sincronización de la matriz sobre renglones en stock.', true);

-- 1) Deshacer lo que la matriz K52 cambió hoy en renglones que ya estaban en el estante o retirados.
update panol_obra_materiales_snapshot set cantidad = 1 where id = '9c5a27c8-0451-4c25-8bea-1bc384a3fd36' and cantidad = 3; -- TV 43" 52-24
update panol_obra_materiales_snapshot set cantidad = 1 where id = 'df9a4626-fd65-439d-bb16-58045f186102' and cantidad = 3; -- TV 43" 52-25
update panol_obra_materiales_snapshot set cantidad = 2 where id = '9370dd6e-40f9-4246-9ff3-3c2fa621c893' and cantidad = 3; -- TV 43" 52-26
update panol_obra_materiales_snapshot set cantidad = 2 where id = '9f1a53c3-09a2-4b83-9f4a-4e5751e64d5e' and cantidad = 1; -- TV 32" 52-24 (retirado)
update panol_obra_materiales_snapshot set cantidad = 2 where id = '356355f9-a5a1-4b50-80e7-3e30ee33b0df' and cantidad = 1; -- TV 32" 52-25 (en pañol)

-- 2) Dar de baja lo que figura en el estante y no está.
insert into panol_obra_materiales_snapshot (
  obra_id, obra_origen_id, material_id, requisito_material_id, descripcion, codigo,
  cantidad, cantidad_egresada, unidad, rubro, tipo, tipo_label, source, estado,
  recepcion_estado, recepcion_updated_at, egreso_at, stock_sede, tipo_pedido,
  es_regularizacion, egreso_nota
)
select o.id, o.id, m.id, 'a5ad1e8a-6083-4eac-b0a3-1039bf706548', m.descripcion, m.codigo,
       1, 1, 'unidad', 'Electrodomésticos', 'egreso_producto', 'Regularización', 'egreso_producto', 'egresado',
       'egresado', now(), now(), 'Chubut', 'estandar',
       true, 'Regularización 07/12/2026 (revisión TV 43"): no está en el estante. ' || v.motivo
from (values
  ('52-24', '9fa4d195-0da9-4d28-8463-32a2195d587d'::uuid, 'El aviso del 22/09 traía 1 TV por barco y se dio por recibido el renglón de 2.'),
  ('52-25', '9fa4d195-0da9-4d28-8463-32a2195d587d'::uuid, 'El aviso del 22/09 traía 1 TV por barco y se dio por recibido el renglón de 2.'),
  ('52-26', '9fa4d195-0da9-4d28-8463-32a2195d587d'::uuid, 'El aviso del 22/09 traía 1 TV por barco y se dio por recibido el renglón de 2.'),
  ('52-26', '9fa4d195-0da9-4d28-8463-32a2195d587d'::uuid, 'Llegó con el aviso del 22/09 y no tiene retiro registrado.'),
  ('55-3',  '9fa4d195-0da9-4d28-8463-32a2195d587d'::uuid, 'Llegó con el remito Grupo Marquez del 30/10 y no tiene retiro registrado.'),
  ('52-23', 'a5ad1e8a-6083-4eac-b0a3-1039bf706548'::uuid, 'El conteo inicial del 10/07 contó 2 y sólo una tiene retiro registrado (barco terminado el 26/11).'),
  ('43-30', 'a5ad1e8a-6083-4eac-b0a3-1039bf706548'::uuid, 'Contada en el conteo inicial del 10/07, sin retiro registrado.'),
  ('55-1',  'a5ad1e8a-6083-4eac-b0a3-1039bf706548'::uuid, 'El 10/08 se pasó a En pañol el renglón de la lista de obra además del conteo inicial; las 2 TV del 55-1 ya tienen retiro registrado.'),
  ('43-30', '03799ebb-10c9-450d-95e1-bf34ac973c9f'::uuid, 'Llegó con el remito "TV" del 25/08 y no tiene retiro registrado.')
) as v(obra, material, motivo)
join produccion_obras o on o.codigo = v.obra
join panol_materiales m on m.id = v.material;
