CREATE OR REPLACE FUNCTION public.consumibles_corregir_pedido(p_pedido uuid, p_version timestamp with time zone, p_items jsonb, p_nota text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_pedido public.consumibles_pedidos%rowtype;
  v_materiales uuid[];
  v_total integer;
begin
  if not public.panol_es_operador_solicitudes() then
    raise exception 'No tenés permiso para editar pedidos de consumibles' using errcode = '42501';
  end if;

  select * into v_pedido from public.consumibles_pedidos where id = p_pedido for update;
  if v_pedido.estado is distinct from 'pedido' then
    raise exception 'El pedido debe estar confirmado y abierto para editarlo';
  end if;
  if v_pedido.updated_at is distinct from p_version then
    raise exception 'El pedido cambió en otro equipo. Cancelá la edición y actualizá la lista';
  end if;
  if exists (
    select 1
      from public.consumibles_movimientos m
      join public.consumibles_pedido_items i on i.id = m.pedido_item_id
     where i.pedido_id = p_pedido
  ) then
    raise exception 'El pedido ya tiene ingresos registrados';
  end if;

  if jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Cargá los productos del pedido';
  end if;
  select array_agg(material_id), count(*) into v_materiales, v_total
    from jsonb_to_recordset(p_items) as r(material_id uuid, cantidad numeric)
   where material_id is not null and cantidad > 0 and cantidad < 'Infinity'::numeric;
  if v_total = 0 or v_total <> jsonb_array_length(p_items)
      or v_total <> (select count(distinct id) from unnest(v_materiales) as t(id)) then
    raise exception 'Dejá al menos un producto y cargá cantidades mayores a cero sin repetir productos';
  end if;

  perform set_config('klasea.corrigiendo_pedido_consumibles', p_pedido::text, true);

  delete from public.consumibles_pedido_items
   where pedido_id = p_pedido and material_id <> all(v_materiales);

  insert into public.consumibles_pedido_items as i
    (pedido_id, material_id, cantidad, unidad_compra, factor, costo_compra_ars)
  select p_pedido, r.material_id, r.cantidad, r.unidad_compra, coalesce(r.factor, 1), r.costo_compra_ars
    from jsonb_to_recordset(p_items) as r(
      material_id uuid, cantidad numeric, unidad_compra text, factor numeric, costo_compra_ars numeric
    )
  on conflict (pedido_id, material_id) do update
    set cantidad = excluded.cantidad
    where i.cantidad is distinct from excluded.cantidad;

  perform set_config('klasea.corrigiendo_pedido_consumibles', '', true);

  update public.consumibles_pedidos
     set nota = nullif(btrim(p_nota), '')
   where id = p_pedido
   returning * into v_pedido;

  return jsonb_build_object(
    'updated_at', v_pedido.updated_at,
    'nota', v_pedido.nota,
    'items', (select jsonb_agg(to_jsonb(i)) from public.consumibles_pedido_items i where i.pedido_id = p_pedido)
  );
end;
$function$;
