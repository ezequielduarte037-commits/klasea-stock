CREATE OR REPLACE FUNCTION public.panol_stock_movimiento_delta(p_source text, p_estado text, p_recepcion_estado text, p_cantidad numeric, p_cantidad_egresada numeric)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case
    when p_estado in ('en_panol', 'recibido', 'parcial')
     and (
       p_recepcion_estado in ('recibido', 'parcial')
       or coalesce(p_source, '') in (
         'stock_general', 'remito', 'transferencia_ingreso',
         'ajuste_ingreso', 'reclasificacion_ingreso'
       )
       or coalesce(p_source, '') like 'stock\_%' escape '\'
       or coalesce(p_source, '') like 'transferencia\_ingreso%' escape '\'
     )
      then coalesce(p_cantidad, 0)
    when coalesce(p_source, '') like 'egreso%'
      or coalesce(p_source, '') like 'transferencia\_egreso%' escape '\'
      or coalesce(p_source, '') in ('conteo_fisico_reversion', 'reclasificacion_egreso')
      then -abs(coalesce(nullif(p_cantidad_egresada, 0), p_cantidad, 0))
    else 0
  end;
$function$;
