CREATE OR REPLACE FUNCTION public.panol_modelo_de_obra(p_obra_id uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select regexp_replace(
    regexp_replace(
      upper(coalesce(
        nullif(to_jsonb(o) ->> 'modelo', ''),
        nullif(o.linea_nombre, ''),
        split_part(coalesce(o.codigo, ''), '-', 1)
      )),
      '[^A-Z0-9]+', '', 'g'
    ),
    '^K', ''
  )
  from public.produccion_obras o
  where o.id = p_obra_id
  limit 1;
$function$;
