CREATE OR REPLACE FUNCTION public.panol_catalog_brand_hits(p_text text)
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select coalesce(array_agg(distinct brand order by brand), '{}'::text[])
  from public.panol_catalog_brand_patterns()
  where coalesce(p_text, '') ~* pattern
$function$;
