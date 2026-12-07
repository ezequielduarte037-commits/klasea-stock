CREATE OR REPLACE FUNCTION public.panol_append_catalog_brands(p_notas text, p_marcas text[])
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare
  v_notas text := coalesce(nullif(btrim(p_notas), ''), '');
  v_missing text[];
  v_add text;
begin
  select coalesce(array_agg(m order by m), '{}'::text[])
  into v_missing
  from unnest(coalesce(p_marcas, '{}'::text[])) m
  where position(lower(m) in lower(v_notas)) = 0;

  if cardinality(v_missing) = 0 then
    return nullif(v_notas, '');
  end if;

  v_add := 'Marca/modelo detectado: ' || array_to_string(v_missing, ', ');
  if v_notas = '' then
    return v_add;
  end if;

  return v_notas || E'\n' || v_add;
end $function$;
