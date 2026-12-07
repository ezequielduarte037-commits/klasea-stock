CREATE OR REPLACE FUNCTION public.panol_snapshot_estado_from_recepcion(p_estado text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case
    when lower(coalesce(p_estado, '')) in ('recibido', 'parcial') then 'en_panol'
    else null
  end;
$function$;
