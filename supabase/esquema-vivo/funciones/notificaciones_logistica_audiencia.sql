CREATE OR REPLACE FUNCTION public.notificaciones_logistica_audiencia(p_evento jsonb, p_cambio text)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(array_agg(p.id), '{}'::uuid[]) from public.profiles p
  where coalesce((to_jsonb(p)->>'activo')::boolean,true) and p.role::text <> 'cliente'
    and (p.is_admin or p.role::text in ('admin','compras','tecnica','administracion'))
    and (
      (p_cambio in ('solicitado','fecha_aceptada') and (p.is_admin or p.role::text in ('admin','compras')))
      or (p_cambio='fecha_propuesta' and (p.id::text=p_evento->>'created_by' or p.is_admin or p.role::text='admin'))
      -- Una solicitud que nunca se confirmó no estaba en la agenda de nadie más:
      -- su cancelación sólo le importa a quien la pidió y a quien coordina.
      or (p_cambio='cerrado_sin_confirmar' and (p.id::text=p_evento->>'created_by' or p.is_admin or p.role::text in ('admin','compras')))
      or p_cambio in ('confirmado','reprogramado','realizado','cancelado','movimiento','recordatorio')
    );
$function$;
