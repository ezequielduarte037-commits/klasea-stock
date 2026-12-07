CREATE OR REPLACE FUNCTION public.notificaciones_push_recordatorios()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_row record; v_when timestamptz; v_hora time; v_count integer := 0; v_payload jsonb; v_local timestamp; v_tipo text;
begin
  v_local := now() at time zone 'America/Argentina/Buenos_Aires';
  for v_row in select * from public.calendario_eventos
    where estado='confirmado' and coalesce(fecha_confirmada,fecha) between v_local::date and (v_local+interval '60 minutes')::date
      and (clase='solicitud_logistica' or (clase='evento' and tipo in ('desmolde','traslado','botadura','entrega','entrega_material')))
  loop
    v_hora := coalesce(v_row.hora_confirmada,case when v_row.hora ~ '^([01]?[0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$' then v_row.hora::time end);
    v_when := (coalesce(v_row.fecha_confirmada,v_row.fecha)+coalesce(v_hora,'23:59:59'::time)) at time zone 'America/Argentina/Buenos_Aires';
    if v_when <= now() then continue; end if;
    -- Dos avisos por movimiento confirmado: uno a la mañana (07 a 10 h) para
    -- organizarse y sumarse, y otro en la hora previa si tiene horario.
    if v_hora is not null and v_when <= now()+interval '60 minutes' then
      v_tipo := 'hora';
    elsif coalesce(v_row.fecha_confirmada,v_row.fecha) = v_local::date
      and v_local::time >= '07:00'::time and v_local::time < '10:00'::time then
      v_tipo := 'hoy';
    else continue;
    end if;
    v_payload := jsonb_build_object('title',case when v_tipo='hoy' then 'Hoy hay un movimiento'
        else 'Movimiento a las '||to_char(v_hora,'HH24:MI') end,
      'body',public.notificaciones_logistica_detalle(to_jsonb(v_row)),
      'url','/calendario?open='||v_row.id,'tag','logistica:'||v_row.id,'clave','logistica:'||v_row.id,
      'fecha',v_row.logistica_notificada_at,'urgency','high','recordatorio',true,'logisticaId',v_row.id);
    v_count := v_count+public.notificaciones_push_encolar(
      public.notificaciones_logistica_audiencia(to_jsonb(v_row),'recordatorio'),null,'logistica',
      'recordatorio:'||v_row.id||':'||coalesce(v_row.fecha_confirmada,v_row.fecha)||':'||v_tipo||':'||coalesce(v_hora::text,'sin-hora')||':'||coalesce(v_row.logistica_notificada_at::text,''),
      v_payload,v_when);
  end loop;
  -- Retención limitada: conserva pendientes y fallos recientes para diagnóstico.
  delete from public.notificaciones_push_outbox where status in ('sent','skipped','failed') and created_at < now()-interval '30 days';
  return v_count;
end;
$function$;
