CREATE OR REPLACE FUNCTION public.panol_cierre_puede_excepcion(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.is_panol_manager(p_uid);
$function$;
