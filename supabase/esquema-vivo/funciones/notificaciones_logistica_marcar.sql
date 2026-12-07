CREATE OR REPLACE FUNCTION public.notificaciones_logistica_marcar()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_cambio text;
begin
  if not (new.clase='solicitud_logistica' or (new.clase='evento'
    and new.tipo in ('desmolde','traslado','botadura','entrega','entrega_material'))) then
    return new;
  end if;
  if tg_op='INSERT' then
    v_cambio := case when new.clase='evento' then 'movimiento' else new.estado end;
  elsif row(new.clase,new.tipo,new.estado,new.fecha,new.hora,new.fecha_solicitada,new.hora_solicitada,
    new.fecha_propuesta,new.hora_propuesta,new.fecha_confirmada,new.hora_confirmada,new.transportes,
    new.tipo_transporte,new.proveedor_logistico,new.paradas,new.carga,new.titulo,new.obra,new.prioridad)
    is distinct from row(old.clase,old.tipo,old.estado,old.fecha,old.hora,old.fecha_solicitada,old.hora_solicitada,
    old.fecha_propuesta,old.hora_propuesta,old.fecha_confirmada,old.hora_confirmada,old.transportes,
    old.tipo_transporte,old.proveedor_logistico,old.paradas,old.carga,old.titulo,old.obra,old.prioridad) then
    v_cambio := case
      when new.estado is distinct from old.estado then new.estado
      when new.estado='confirmado' and row(new.fecha,new.hora,new.fecha_confirmada,new.hora_confirmada)
        is distinct from row(old.fecha,old.hora,old.fecha_confirmada,old.hora_confirmada) then 'reprogramado'
      when new.clase='evento' then 'movimiento' else new.estado end;
  else
    new.logistica_notificada_at := old.logistica_notificada_at;
    new.logistica_notificada_por := old.logistica_notificada_por;
    new.logistica_cambio := old.logistica_cambio;
    return new;
  end if;
  new.logistica_notificada_at := clock_timestamp();
  new.logistica_notificada_por := case when tg_op='INSERT' then coalesce(auth.uid(),new.created_by) else auth.uid() end;
  new.logistica_cambio := v_cambio;
  return new;
end;
$function$;
