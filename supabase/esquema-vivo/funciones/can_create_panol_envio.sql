CREATE OR REPLACE FUNCTION public.can_create_panol_envio(p_sede text, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.is_panol_manager(p_uid)
    or public.can_receive_envio(p_sede, p_uid)
    or exists (
      select 1
      from public.profiles p
      where p.id = p_uid
        and (coalesce(p.is_admin, false) or p.role = 'tecnica')
    )
  );
$function$;
