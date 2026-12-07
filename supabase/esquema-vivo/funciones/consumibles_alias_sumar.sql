CREATE OR REPLACE FUNCTION public.consumibles_alias_sumar(p_alias text, p_nombre text, p_descripcion text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case
    when nullif(btrim(coalesce(p_nombre, '')), '') is null then p_alias
    when lower(btrim(p_nombre)) = lower(btrim(coalesce(p_descripcion, ''))) then p_alias
    when nullif(btrim(coalesce(p_alias, '')), '') is null then btrim(p_nombre)
    when position(lower(btrim(p_nombre)) in lower(p_alias)) > 0 then p_alias
    else btrim(p_alias) || ' · ' || btrim(p_nombre)
  end
$function$;
