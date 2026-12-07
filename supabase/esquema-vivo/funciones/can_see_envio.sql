CREATE OR REPLACE FUNCTION public.can_see_envio(p_sede text, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.is_panol_viewer(p_uid)
    or exists (
      select 1
      from public.profiles p
      where p.id = p_uid
        and p.role = 'panol'
        and coalesce(p.sede, '') in ('Ambas', p_sede)
    )
  );
$function$;
