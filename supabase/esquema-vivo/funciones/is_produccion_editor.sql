CREATE OR REPLACE FUNCTION public.is_produccion_editor(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
      from public.profiles p
     where p.id = p_user_id
       and (
         coalesce(p.is_admin, false)
         or p.role::text in ('admin', 'oficina', 'tecnica')
       )
  );
$function$;
