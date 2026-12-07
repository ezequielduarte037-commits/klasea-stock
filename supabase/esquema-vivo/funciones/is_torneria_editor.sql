CREATE OR REPLACE FUNCTION public.is_torneria_editor(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.is_torneria_viewer(p_uid);
$function$;
