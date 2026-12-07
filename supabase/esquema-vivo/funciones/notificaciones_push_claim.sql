CREATE OR REPLACE FUNCTION public.notificaciones_push_claim(p_limit integer DEFAULT 20)
 RETURNS SETOF notificaciones_push_outbox
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.notificaciones_push_outbox set status = 'skipped', last_error = 'Aviso vencido'
   where status in ('pending','processing') and expires_at <= now();
  update public.notificaciones_push_outbox set status = 'failed', last_error = 'Reintentos agotados'
   where attempts >= 5 and (status = 'pending' or (status = 'processing' and locked_at < now() - interval '2 minutes'));
  return query
  with candidatas as (
    select id from public.notificaciones_push_outbox
    where attempts < 5 and expires_at > now() and available_at <= now()
      and (status = 'pending' or (status = 'processing' and locked_at < now() - interval '2 minutes'))
    order by available_at, created_at for update skip locked limit greatest(1, least(p_limit, 40))
  )
  update public.notificaciones_push_outbox o
    set status = 'processing', attempts = o.attempts + 1, lease_id = gen_random_uuid(), locked_at = now()
    from candidatas c where o.id = c.id returning o.*;
end;
$function$;
