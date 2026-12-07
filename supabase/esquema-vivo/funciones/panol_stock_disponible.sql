CREATE OR REPLACE FUNCTION public.panol_stock_disponible(p_material_id uuid, p_sede text DEFAULT NULL::text)
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select greatest(coalesce(sum(public.panol_stock_movimiento_delta(
    s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
  )), 0), 0)
  from public.panol_obra_materiales_snapshot s
  left join public.panol_envios e on e.id = s.panol_envio_id
  where s.material_id = p_material_id
    and (
      p_sede is null
      or lower(coalesce(s.stock_sede, e.sede, '')) = lower(p_sede)
    );
$function$;
