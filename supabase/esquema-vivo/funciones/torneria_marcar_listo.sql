CREATE OR REPLACE FUNCTION public.torneria_marcar_listo(p_operacion_item_ids uuid[], p_etapa text, p_listo boolean DEFAULT true)
 RETURNS SETOF torneria_operacion_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
begin
  if not public.is_torneria_editor(v_uid) then
    raise exception 'Sin permiso para preparar materiales';
  end if;
  if p_etapa not in ('envio', 'retiro') then
    raise exception 'Etapa de preparacion invalida';
  end if;
  if coalesce(array_length(p_operacion_item_ids, 1), 0) = 0 then
    raise exception 'Selecciona al menos un material';
  end if;

  if p_etapa = 'envio' then
    if exists (
      select 1
      from public.torneria_operacion_items oi
      join public.torneria_items item on item.id = oi.item_id
      join public.torneria_operaciones op on op.id = oi.operacion_id
      where oi.id = any(p_operacion_item_ids)
        and (
          oi.cantidad_enviada >= oi.cantidad_requerida
          or (
            not item.es_resultado
            and lower(coalesce(op.origen, 'astillero')) = 'astillero'
            and item.compra_estado not in ('recibido_astillero', 'no_aplica')
          )
        )
    ) then
      raise exception 'Hay materiales que aun no estan recibidos en astillero o ya fueron enviados';
    end if;

    update public.torneria_operacion_items
       set listo_envio_at = case when p_listo then now() else null end,
           listo_envio_por = case when p_listo then v_uid else null end,
           updated_at = now()
     where id = any(p_operacion_item_ids);
  else
    if exists (
      select 1
      from public.torneria_operacion_items oi
      where oi.id = any(p_operacion_item_ids)
        and oi.cantidad_enviada <= oi.cantidad_recibida
    ) then
      raise exception 'Hay materiales que no tienen cantidades pendientes de retiro';
    end if;

    update public.torneria_operacion_items
       set listo_retiro_at = case when p_listo then now() else null end,
           listo_retiro_por = case when p_listo then v_uid else null end,
           updated_at = now()
     where id = any(p_operacion_item_ids);
  end if;

  insert into public.torneria_historial(
    proceso_id, entidad, entidad_id, accion, detalle, actor_id
  )
  select distinct
    op.proceso_id,
    'preparacion',
    op.proceso_id,
    case
      when p_etapa = 'envio' and p_listo then 'listo_para_enviar'
      when p_etapa = 'retiro' and p_listo then 'listo_para_retirar'
      else 'preparacion_reabierta'
    end,
    jsonb_build_object(
      'etapa', p_etapa,
      'listo', p_listo,
      'operacion_item_ids', to_jsonb(p_operacion_item_ids)
    ),
    v_uid
  from public.torneria_operacion_items oi
  join public.torneria_operaciones op on op.id = oi.operacion_id
  where oi.id = any(p_operacion_item_ids);

  return query
  select *
  from public.torneria_operacion_items
  where id = any(p_operacion_item_ids);
end;
$function$;
