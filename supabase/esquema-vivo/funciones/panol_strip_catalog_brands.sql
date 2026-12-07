CREATE OR REPLACE FUNCTION public.panol_strip_catalog_brands(p_text text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare
  v text := coalesce(p_text, '');
  r record;
begin
  for r in select * from public.panol_catalog_brand_patterns() loop
    v := regexp_replace(v, r.pattern, ' ', 'gi');
  end loop;

  v := regexp_replace(v, '\s+', ' ', 'g');
  v := regexp_replace(v, '\s+([,.;:])', '\1', 'g');
  return nullif(btrim(v), '');
end $function$;
