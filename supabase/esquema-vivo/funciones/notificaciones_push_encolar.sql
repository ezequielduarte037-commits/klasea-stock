CREATE OR REPLACE FUNCTION public.notificaciones_push_encolar(p_users uuid[], p_actor uuid, p_categoria text, p_key text, p_payload jsonb, p_expires_at timestamp with time zone DEFAULT (now() + '24:00:00'::interval), p_disponible timestamp with time zone DEFAULT now(), p_agrupar boolean DEFAULT false)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_count integer;
begin
  insert into public.notificaciones_push_outbox(subscription_id, user_id, event_key, categoria, payload, expires_at, available_at)
  select s.id, s.user_id, p_key, p_categoria,
    p_payload || jsonb_build_object('userId', s.user_id, 'categoria', p_categoria), p_expires_at, p_disponible
  from public.notificaciones_push_suscripciones s
  join public.profiles p on p.id = s.user_id
  left join public.notificaciones_push_preferencias pref on pref.user_id = s.user_id
  where s.enabled and coalesce((to_jsonb(p)->>'activo')::boolean,true) and not p.is_demo and p.role::text <> 'cliente'
    and s.user_id = any(p_users) and s.user_id is distinct from p_actor
    and coalesce(pref.push_enabled, true)
    and p_categoria = any(coalesce(pref.categorias, array['logistica','compras','panol','revisiones']::text[]))
    and p_expires_at > now()
  on conflict(subscription_id, event_key) do update
    set payload = notificaciones_push_outbox.payload || jsonb_build_object(
          'n', coalesce((notificaciones_push_outbox.payload->>'n')::int, 1) + 1,
          'body', left(concat_ws(' · ',
            (notificaciones_push_outbox.payload->>'primero') || ' y '
              || coalesce((notificaciones_push_outbox.payload->>'n')::int, 1) || ' más',
            nullif(notificaciones_push_outbox.payload->>'contexto', '')), 240))
    where p_agrupar and notificaciones_push_outbox.status = 'pending';
  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;
