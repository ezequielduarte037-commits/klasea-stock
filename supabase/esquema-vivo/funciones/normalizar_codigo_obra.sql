CREATE OR REPLACE FUNCTION public.normalizar_codigo_obra(p_texto text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE PARALLEL SAFE
AS $function$
  select regexp_replace(regexp_replace(upper(trim(coalesce(p_texto, ''))), '^K', ''), '[^A-Z0-9]', '', 'g')
$function$;
