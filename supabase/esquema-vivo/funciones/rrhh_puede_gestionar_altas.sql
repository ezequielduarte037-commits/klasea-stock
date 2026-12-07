CREATE OR REPLACE FUNCTION public.rrhh_puede_gestionar_altas(p_user_id uuid DEFAULT auth.uid())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.profiles p where p.id = p_user_id
    and lower(coalesce(p.role::text,'')) <> 'panol'
    and (coalesce(p.is_admin,false) or lower(coalesce(p.role::text,'')) in ('admin','rrhh','administracion','tecnica')));
$function$;
