CREATE OR REPLACE FUNCTION public.panol_puede_confirmar_ficha()
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and coalesce(activo,true) and not coalesce(is_demo,false)
      and (coalesce(is_admin,false) or role::text in ('tecnica','admin'))
  );
$function$;
