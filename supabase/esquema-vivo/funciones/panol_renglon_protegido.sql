CREATE OR REPLACE FUNCTION public.panol_renglon_protegido(p_estado text, p_recepcion_estado text, p_source text, p_cantidad_egresada numeric)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select
    coalesce(p_cantidad_egresada, 0) > 0
    or lower(coalesce(p_estado, '')) = 'egresado'
    or (
      lower(coalesce(p_estado, '')) in ('en_panol', 'recibido', 'parcial')
      and lower(coalesce(p_source, '')) <> 'ajuste_ubicacion'
      and (
        lower(coalesce(p_recepcion_estado, '')) in ('recibido', 'parcial')
        or lower(coalesce(p_source, '')) in ('stock_general', 'remito', 'transferencia_ingreso', 'ajuste_ingreso', 'reclasificacion_ingreso')
        or lower(coalesce(p_source, '')) like 'stock\_%'
        or lower(coalesce(p_source, '')) like 'transferencia\_ingreso%'
      )
    );
$function$;
