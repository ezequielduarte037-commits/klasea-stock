CREATE OR REPLACE FUNCTION public.compras_puede_planificar(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and exists (
    select 1 from public.profiles p
    where p.id = p_uid and (coalesce(p.is_admin, false) or p.role in ('admin', 'compras', 'oficina'))
  );
$function$;
