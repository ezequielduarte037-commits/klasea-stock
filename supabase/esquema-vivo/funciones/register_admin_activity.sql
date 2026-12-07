CREATE OR REPLACE FUNCTION public.register_admin_activity(p_session_id uuid, p_event_type text, p_route text DEFAULT NULL::text, p_duration_seconds integer DEFAULT NULL::integer, p_device_type text DEFAULT 'unknown'::text, p_timezone text DEFAULT NULL::text, p_metadata jsonb DEFAULT '{}'::jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_username text;
  v_event_type text := lower(coalesce(p_event_type, ''));
  v_route text := nullif(left(trim(coalesce(p_route, '')), 300), '');
  v_device text := lower(coalesce(p_device_type, 'unknown'));
begin
  if v_user_id is null or p_session_id is null then
    return false;
  end if;

  select p.username into v_username
  from public.profiles p
  where p.id = v_user_id;

  -- Solo se rastrea la cuenta solicitada. Ningun otro usuario genera filas.
  if lower(trim(coalesce(v_username, ''))) <> 'admin' then
    return false;
  end if;

  if v_event_type not in ('session_start', 'page_view', 'heartbeat', 'session_end') then
    raise exception 'Tipo de actividad no permitido';
  end if;
  if v_device not in ('desktop', 'tablet', 'mobile', 'unknown') then
    v_device := 'unknown';
  end if;

  insert into public.admin_activity_sessions (
    id, user_id, username, started_at, last_seen_at, ended_at,
    initial_route, last_route, page_views, device_type, timezone
  ) values (
    p_session_id, v_user_id, v_username, now(), now(),
    case when v_event_type = 'session_end' then now() else null end,
    v_route, v_route,
    case when v_event_type in ('session_start', 'page_view') then 1 else 0 end,
    v_device, nullif(left(coalesce(p_timezone, ''), 100), '')
  )
  on conflict (id) do update set
    last_seen_at = now(),
    ended_at = case
      when v_event_type = 'session_end' then now()
      else public.admin_activity_sessions.ended_at
    end,
    last_route = coalesce(v_route, public.admin_activity_sessions.last_route),
    page_views = public.admin_activity_sessions.page_views
      + case when v_event_type = 'page_view' then 1 else 0 end;

  if v_event_type <> 'heartbeat' then
    insert into public.admin_activity_events (
      session_id, user_id, event_type, route, duration_seconds, metadata
    ) values (
      p_session_id,
      v_user_id,
      v_event_type,
      v_route,
      greatest(coalesce(p_duration_seconds, 0), 0),
      case
        when jsonb_typeof(coalesce(p_metadata, '{}'::jsonb)) = 'object'
          then coalesce(p_metadata, '{}'::jsonb)
        else '{}'::jsonb
      end
    );
  end if;

  return true;
end;
$function$;
