CREATE OR REPLACE FUNCTION public.is_panol_manager(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = p_uid
      and (
        coalesce(p.is_admin, false)
        or p.role in ('admin', 'compras', 'tecnica')
      )
  );
$function$;
