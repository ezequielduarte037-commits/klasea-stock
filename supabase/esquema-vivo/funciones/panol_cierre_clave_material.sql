CREATE OR REPLACE FUNCTION public.panol_cierre_clave_material(p_material_id uuid, p_descripcion text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select coalesce(p_material_id::text, 'desc:' || lower(btrim(coalesce(p_descripcion, ''))));
$function$;
