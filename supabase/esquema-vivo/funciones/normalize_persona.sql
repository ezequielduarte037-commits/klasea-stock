CREATE OR REPLACE FUNCTION public.normalize_persona(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select lower(trim(regexp_replace(coalesce(p,''), '\s+', ' ', 'g')))
$function$;
