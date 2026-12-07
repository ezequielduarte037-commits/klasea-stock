CREATE OR REPLACE FUNCTION public.can_read_admin_activity()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and lower(trim(coalesce(p.username, ''))) = 'ezequiel.adm'
  );
$function$;
