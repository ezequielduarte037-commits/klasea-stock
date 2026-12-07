CREATE OR REPLACE FUNCTION public.panol_conteo_puede_resolver(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and exists (
    select 1 from public.profiles p
    where p.id = p_uid and (coalesce(p.is_admin, false) or p.role in ('admin', 'oficina', 'compras'))
  );
$function$;
