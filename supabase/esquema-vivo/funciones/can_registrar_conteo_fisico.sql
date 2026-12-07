CREATE OR REPLACE FUNCTION public.can_registrar_conteo_fisico(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.is_panol_manager(p_uid)
    or exists (
      select 1
      from public.profiles p
      where p.id = p_uid
        and (
          coalesce(p.is_admin, false)
          or p.role in ('admin', 'panol', 'tecnica', 'oficina')
        )
    )
  );
$function$;
