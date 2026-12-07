CREATE OR REPLACE FUNCTION public.torneria_recalcular_operacion(p_operacion_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_estado text;
begin
  update public.torneria_operacion_items oi
     set cantidad_enviada = coalesce((
           select sum(mi.cantidad)
           from public.torneria_movimiento_items mi
           join public.torneria_movimientos m on m.id = mi.movimiento_id
           where mi.operacion_item_id = oi.id and m.tipo = 'salida'
         ), 0),
         cantidad_recibida = coalesce((
           select sum(mi.cantidad)
           from public.torneria_movimiento_items mi
           join public.torneria_movimientos m on m.id = mi.movimiento_id
           where mi.operacion_item_id = oi.id and m.tipo = 'recepcion'
         ), 0),
         updated_at = now()
   where oi.operacion_id = p_operacion_id;

  select case
           when count(*) = 0 then 'pendiente'
           when bool_and(cantidad_recibida >= cantidad_requerida) then 'recibido'
           when bool_or(cantidad_recibida > 0)
             or bool_or(cantidad_enviada > 0 and cantidad_enviada < cantidad_requerida)
             then 'parcial'
           when bool_and(cantidad_enviada >= cantidad_requerida) then 'enviado'
           when bool_or(cantidad_enviada > 0) then 'parcial'
           else 'pendiente'
         end
    into v_estado
    from public.torneria_operacion_items oi
    join public.torneria_items ti on ti.id = oi.item_id and ti.activo
   where oi.operacion_id = p_operacion_id;

  update public.torneria_operaciones
     set estado = coalesce(v_estado, 'pendiente'),
         updated_at = now(),
         updated_by = coalesce(auth.uid(), updated_by)
   where id = p_operacion_id
     and estado <> 'cancelado';
end;
$function$;
