CREATE OR REPLACE FUNCTION public.revision_dias_habiles(p_desde date, p_cantidad integer)
 RETURNS TABLE(n integer, dia date)
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select (row_number() over (order by d) - 1)::integer, d::date
  from generate_series(p_desde, p_desde + (p_cantidad * 2 + 14), interval '1 day') d
  where extract(isodow from d) < 6
  limit greatest(p_cantidad, 0);
$function$;
