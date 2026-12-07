CREATE OR REPLACE FUNCTION public.panol_conteo_tolerancia(p_teorico numeric)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select greatest(2, abs(coalesce(p_teorico, 0)) * 0.05);
$function$;
