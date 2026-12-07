CREATE OR REPLACE FUNCTION public.notificaciones_logistica_encolar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_evento jsonb; v_cambio text; v_actor uuid; v_titulo text; v_body text; v_key text; v_audiencia text;
begin
  if tg_op='DELETE' then
    v_evento := to_jsonb(old); v_cambio := 'cancelado'; v_actor := auth.uid();
    if old.estado in ('cancelado','realizado') or coalesce(old.fecha_confirmada,old.fecha) < (now() at time zone 'America/Argentina/Buenos_Aires')::date then return old; end if;
    v_key := 'logistica:'||old.id||':eliminado:'||clock_timestamp();
  else
    if tg_op='UPDATE' and new.logistica_notificada_at is not distinct from old.logistica_notificada_at then return new; end if;
    v_evento := to_jsonb(new); v_cambio := new.logistica_cambio; v_actor := new.logistica_notificada_por;
    v_key := 'logistica:'||new.id||':'||new.logistica_notificada_at;
  end if;
  if not (v_evento->>'clase'='solicitud_logistica' or (v_evento->>'clase'='evento'
    and v_evento->>'tipo' in ('desmolde','traslado','botadura','entrega','entrega_material'))) then
    return coalesce(new,old);
  end if;
  v_audiencia := v_cambio;
  if v_cambio in ('cancelado','realizado') and tg_op <> 'INSERT' and old.clase='solicitud_logistica'
    and old.estado <> 'confirmado' and old.confirmado_at is null and old.fecha_confirmada is null then
    v_audiencia := 'cerrado_sin_confirmar';
  end if;
  v_titulo := case v_cambio when 'solicitado' then 'Nueva solicitud logística' when 'fecha_propuesta' then 'Propuesta de fecha'
    when 'fecha_aceptada' then 'Fecha aceptada: falta confirmar' when 'confirmado' then 'Movimiento confirmado'
    when 'reprogramado' then 'Movimiento reprogramado' when 'realizado' then 'Movimiento realizado'
    when 'cancelado' then 'Movimiento cancelado'
    else case v_evento->>'tipo' when 'desmolde' then 'Desmolde programado' when 'botadura' then 'Botadura programada'
      when 'entrega' then 'Entrega programada' when 'entrega_material' then 'Entrega de material programada'
      when 'traslado' then 'Traslado programado' else 'Movimiento programado' end end;
  v_body := public.notificaciones_logistica_detalle(v_evento);
  perform public.notificaciones_push_encolar(public.notificaciones_logistica_audiencia(v_evento,v_audiencia),v_actor,
    'logistica',v_key,jsonb_build_object('title',v_titulo,'body',left(v_body,240),
      'url',case when tg_op='DELETE' then '/calendario' else '/calendario?open='||(v_evento->>'id') end,'tag','logistica:'||(v_evento->>'id'),
      'clave',case when tg_op='DELETE' then null else 'logistica:'||(v_evento->>'id') end,
      'fecha',case when tg_op='DELETE' then null else v_evento->>'logistica_notificada_at' end,
      'logisticaId',v_evento->>'id','logisticaEliminada',tg_op='DELETE',
      'urgency',case when v_cambio in ('reprogramado','cancelado') or v_evento->>'prioridad'='urgente' then 'high' else 'normal' end));
  return coalesce(new,old);
end;
$function$;
