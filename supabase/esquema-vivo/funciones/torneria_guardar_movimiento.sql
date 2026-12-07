CREATE OR REPLACE FUNCTION public.torneria_guardar_movimiento(p_movimiento_id uuid, p_operacion_id uuid, p_tipo text, p_fecha timestamp with time zone, p_responsable text, p_destino text, p_remito text, p_notas text, p_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
  v_item jsonb;
  v_proceso uuid;
begin
  if not public.is_torneria_editor(v_uid) then
    raise exception 'Sin permiso para registrar movimientos';
  end if;
  if p_tipo not in ('salida', 'recepcion') then
    raise exception 'Tipo de movimiento invalido';
  end if;
  if jsonb_typeof(coalesce(p_items, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_items, '[]'::jsonb)) = 0 then
    raise exception 'Carga al menos una cantidad';
  end if;

  select proceso_id into v_proceso
    from public.torneria_operaciones where id = p_operacion_id;
  if v_proceso is null then raise exception 'Operacion inexistente'; end if;

  if p_movimiento_id is null then
    insert into public.torneria_movimientos(
      operacion_id, tipo, fecha, responsable, destino, remito, notas,
      created_by, updated_by
    )
    values (
      p_operacion_id, p_tipo, coalesce(p_fecha, now()),
      nullif(btrim(p_responsable), ''), nullif(btrim(p_destino), ''),
      nullif(btrim(p_remito), ''), nullif(btrim(p_notas), ''), v_uid, v_uid
    )
    returning id into v_id;
  else
    update public.torneria_movimientos
       set operacion_id = p_operacion_id,
           tipo = p_tipo,
           fecha = coalesce(p_fecha, fecha),
           responsable = nullif(btrim(p_responsable), ''),
           destino = nullif(btrim(p_destino), ''),
           remito = nullif(btrim(p_remito), ''),
           notas = nullif(btrim(p_notas), ''),
           updated_by = v_uid
     where id = p_movimiento_id
     returning id into v_id;
    if v_id is null then raise exception 'Movimiento inexistente'; end if;
    delete from public.torneria_movimiento_items where movimiento_id = v_id;
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if coalesce((v_item ->> 'cantidad')::numeric, 0) <= 0 then
      continue;
    end if;
    if not exists (
      select 1
      from public.torneria_operacion_items oi
      where oi.id = (v_item ->> 'operacion_item_id')::uuid
        and oi.operacion_id = p_operacion_id
    ) then
      raise exception 'Uno de los componentes no pertenece a la operacion';
    end if;
    insert into public.torneria_movimiento_items(
      movimiento_id, operacion_item_id, cantidad
    )
    values (
      v_id,
      (v_item ->> 'operacion_item_id')::uuid,
      (v_item ->> 'cantidad')::numeric
    );
  end loop;

  if not exists (
    select 1 from public.torneria_movimiento_items where movimiento_id = v_id
  ) then
    raise exception 'Carga al menos una cantidad mayor que cero';
  end if;

  insert into public.torneria_historial(
    proceso_id, entidad, entidad_id, accion, detalle, actor_id
  )
  values (
    v_proceso, 'movimiento', v_id,
    case when p_movimiento_id is null then 'creado' else 'editado' end,
    jsonb_build_object('tipo', p_tipo, 'operacion_id', p_operacion_id, 'items', p_items),
    v_uid
  );

  perform public.torneria_recalcular_operacion(p_operacion_id);
  return v_id;
end;
$function$;
