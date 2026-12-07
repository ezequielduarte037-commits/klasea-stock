CREATE OR REPLACE FUNCTION public.is_torneria_viewer(p_uid uuid)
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
        or p.role::text in ('admin', 'oficina', 'tecnica', 'compras', 'mecanica')
      )
  );
$function$;
