CREATE OR REPLACE FUNCTION public.registrar_uso_pantalla(p_ruta text, p_tab text DEFAULT NULL::text, p_visita boolean DEFAULT true, p_segundos integer DEFAULT 0)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_ruta text := nullif(left(trim(coalesce(p_ruta, '')), 120), '');
  v_tab text := left(trim(coalesce(p_tab, '')), 60);
  v_visitas integer := case when coalesce(p_visita, false) then 1 else 0 end;
  -- Un envío nunca suma más de una hora: una pestaña olvidada no infla el uso.
  v_segundos integer := least(greatest(coalesce(p_segundos, 0), 0), 3600);
begin
  if v_user is null or v_ruta is null then
    return false;
  end if;
  if v_visitas = 0 and v_segundos = 0 then
    return false;
  end if;

  insert into public.uso_pantallas as u (dia, user_id, ruta, tab, visitas, segundos)
  values ((now() at time zone 'America/Argentina/Buenos_Aires')::date, v_user, v_ruta, v_tab, v_visitas, v_segundos)
  on conflict (dia, user_id, ruta, tab) do update set
    visitas = u.visitas + excluded.visitas,
    segundos = u.segundos + excluded.segundos,
    ultima_at = now();

  return true;
end;
$function$;
