CREATE OR REPLACE FUNCTION public.panol_cierre_snapshot_anulado(p_notas text, p_egreso_nota text, p_source text, p_stock_nota text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select concat_ws(' ', p_notas, p_egreso_nota, p_source, p_stock_nota) ilike '%[anulado]%';
$function$;
