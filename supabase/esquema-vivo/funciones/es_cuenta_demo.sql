CREATE OR REPLACE FUNCTION public.es_cuenta_demo(p_uid uuid DEFAULT auth.uid())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce((
    select p.is_demo
    from public.profiles p
    where p.id = p_uid
  ), false);
$function$;
