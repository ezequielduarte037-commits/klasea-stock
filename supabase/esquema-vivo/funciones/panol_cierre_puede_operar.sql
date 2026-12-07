CREATE OR REPLACE FUNCTION public.panol_cierre_puede_operar(p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.is_panol_manager(p_uid)
    or exists (
      select 1 from public.profiles p
      where p.id = p_uid
        and p.role in ('panol', 'oficina')
    )
  );
$function$;
