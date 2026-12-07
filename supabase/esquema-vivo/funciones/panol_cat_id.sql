CREATE OR REPLACE FUNCTION public.panol_cat_id(p_nombre text)
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select id
  from public.panol_categorias
  where public.panol_norm_text(nombre) = public.panol_norm_text(p_nombre)
  order by parent_id nulls first, nombre
  limit 1;
$function$;
