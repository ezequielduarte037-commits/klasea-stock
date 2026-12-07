CREATE OR REPLACE FUNCTION public.torneria_guardar_flete(p_tipo text, p_fecha timestamp with time zone, p_responsable text, p_destino text, p_remito text, p_notas text, p_operaciones jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_flete uuid;
  v_operacion jsonb;
  v_item jsonb;
  v_operacion_id uuid;
  v_operacion_item_id uuid;
  v_movimiento uuid;
  v_movimientos jsonb := '[]'::jsonb;
  v_cantidad numeric;
  v_pendiente numeric;
  v_listo timestamptz;
  v_ultimo_movimiento timestamptz;
begin
  if not public.is_torneria_editor(v_uid) then
    raise exception 'Sin permiso para registrar fletes';
  end if;
  if p_tipo not in ('salida', 'recepcion') then
    raise exception 'Tipo de flete invalido';
  end if;
  if jsonb_typeof(coalesce(p_operaciones, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_operaciones, '[]'::jsonb)) = 0 then
    raise exception 'Selecciona al menos un material';
  end if;

  insert into public.torneria_fletes(
    tipo, fecha, responsable, destino, remito, notas, created_by
  )
  values (
    p_tipo,
    coalesce(p_fecha, now()),
    nullif(btrim(p_responsable), ''),
    nullif(btrim(p_destino), ''),
    nullif(btrim(p_remito), ''),
    nullif(btrim(p_notas), ''),
    v_uid
  )
  returning id into v_flete;

  for v_operacion in
    select value from jsonb_array_elements(p_operaciones)
  loop
    v_operacion_id := (v_operacion ->> 'operacion_id')::uuid;

    if not exists (
      select 1 from public.torneria_operaciones where id = v_operacion_id
    ) then
      raise exception 'Una operacion seleccionada no existe';
    end if;

    for v_item in
      select value
      from jsonb_array_elements(coalesce(v_operacion -> 'items', '[]'::jsonb))
    loop
      v_operacion_item_id := (v_item ->> 'operacion_item_id')::uuid;
      v_cantidad := coalesce((v_item ->> 'cantidad')::numeric, 0);

      select
        case when p_tipo = 'salida' then oi.listo_envio_at else oi.listo_retiro_at end,
        case
          when p_tipo = 'salida'
            then greatest(0, oi.cantidad_requerida - oi.cantidad_enviada)
          else greatest(0, oi.cantidad_enviada - oi.cantidad_recibida)
        end,
        (
          select max(m.fecha)
          from public.torneria_movimiento_items mi
          join public.torneria_movimientos m on m.id = mi.movimiento_id
          where mi.operacion_item_id = oi.id
            and m.tipo = p_tipo
        )
        into v_listo, v_pendiente, v_ultimo_movimiento
      from public.torneria_operacion_items oi
      where oi.id = v_operacion_item_id
        and oi.operacion_id = v_operacion_id;

      if not found then
        raise exception 'Un material no pertenece a la operacion indicada';
      end if;
      if v_listo is null
         or (v_ultimo_movimiento is not null and v_listo <= v_ultimo_movimiento) then
        raise exception 'Todos los materiales deben estar marcados como listos';
      end if;
      if v_cantidad <= 0 or v_cantidad > v_pendiente then
        raise exception 'Cantidad invalida para uno de los materiales';
      end if;
    end loop;

    v_movimiento := public.torneria_guardar_movimiento(
      null,
      v_operacion_id,
      p_tipo,
      coalesce(p_fecha, now()),
      p_responsable,
      p_destino,
      p_remito,
      p_notas,
      v_operacion -> 'items'
    );

    update public.torneria_movimientos
       set flete_id = v_flete,
           updated_at = now()
     where id = v_movimiento;

    v_movimientos := v_movimientos || jsonb_build_array(v_movimiento);
  end loop;

  insert into public.torneria_historial(
    proceso_id, entidad, entidad_id, accion, detalle, actor_id
  )
  select distinct
    op.proceso_id,
    'flete',
    v_flete,
    case when p_tipo = 'salida' then 'flete_salida' else 'flete_retiro' end,
    jsonb_build_object(
      'flete_id', v_flete,
      'tipo', p_tipo,
      'movimiento_ids', v_movimientos,
      'remito', nullif(btrim(p_remito), '')
    ),
    v_uid
  from jsonb_array_elements(p_operaciones) entry
  join public.torneria_operaciones op
    on op.id = (entry ->> 'operacion_id')::uuid;

  return jsonb_build_object(
    'flete_id', v_flete,
    'movimiento_ids', v_movimientos
  );
end;
$function$;
