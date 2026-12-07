CREATE OR REPLACE FUNCTION public.revision_es_dueno(p_modelo text, p_uid uuid DEFAULT auth.uid())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and exists (
    select 1 from public.revision_duenos d join public.profiles p on p.id = d.user_id
    where d.modelo = p_modelo and d.user_id = p_uid and not coalesce(p.is_demo, false));
$function$;
