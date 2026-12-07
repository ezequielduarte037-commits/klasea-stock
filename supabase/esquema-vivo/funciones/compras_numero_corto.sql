CREATE OR REPLACE FUNCTION public.compras_numero_corto(p numeric)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case when p is null then '' when p = trunc(p) then trunc(p)::text
              else rtrim(rtrim(p::text, '0'), '.') end;
$function$;
