CREATE OR REPLACE FUNCTION public.panol_cierre_contar_pendientes()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::int
  from public.panol_obra_cierres
  where estado in ('pendiente', 'en_revision');
$function$;
