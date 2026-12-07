CREATE OR REPLACE FUNCTION public.puede_operar_scanner_panol(p_uid uuid DEFAULT auth.uid())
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
        or lower(coalesce(p.role::text, '')) in (
          'admin', 'panol', 'tecnica', 'compras', 'administracion'
        )
      )
  );
$function$;
