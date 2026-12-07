CREATE OR REPLACE FUNCTION public.can_access_compras_aviso(p_aviso uuid, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.can_manage_compras_aviso(p_uid)
    or exists (
      select 1
      from public.compras_avisos a
      where a.id = p_aviso
        and a.created_by = p_uid
    )
  );
$function$;
