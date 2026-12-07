CREATE OR REPLACE FUNCTION public.torneria_stock_recibido(s panol_obra_materiales_snapshot)
 RETURNS numeric
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select case
    when s.recepcion_estado = 'parcial' then
      least(greatest(public.panol_stock_movimiento_delta(
        s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada), 0),
        case when replace(btrim(s.recepcion_cantidad_recibida), ',', '.') ~ '^\d+(\.\d+)?$'
          then replace(btrim(s.recepcion_cantidad_recibida), ',', '.')::numeric else 0 end)
    else public.panol_stock_movimiento_delta(
      s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada)
  end;
$function$;
