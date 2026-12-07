CREATE OR REPLACE FUNCTION public.torneria_salida_egresa_panol()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_mov  record;
  v_item record;
  v_fila record;
  v_nota text;
begin
  select m.tipo, m.destino, m.responsable, m.remito, m.fecha
    into v_mov
    from public.torneria_movimientos m
   where m.id = new.movimiento_id;

  -- Una recepcion es el regreso del taller: no saca nada del galpon.
  if v_mov.tipo is distinct from 'salida' then
    return new;
  end if;

  select ti.clave, ti.purchase_request_item_id
    into v_item
    from public.torneria_operacion_items oi
    join public.torneria_items ti on ti.id = oi.item_id
   where oi.id = new.operacion_item_id;

  -- Los ingresos anticipados se descuentan por cantidad en su propio trigger.
  -- Sin ninguno de los vínculos no hay fila de Pañol que dar de baja.
  if v_item.purchase_request_item_id is null or exists (
    select 1 from public.torneria_recepciones_panol r
    join public.torneria_operacion_items oi on oi.item_id = r.item_id
    where oi.id = new.operacion_item_id
  ) then
    return new;
  end if;

  v_nota := 'Retirado por Torneria'
    || coalesce(' · ' || nullif(btrim(v_mov.destino), ''), '')
    || coalesce(' · remito ' || nullif(btrim(v_mov.remito), ''), '')
    || coalesce(' · ' || nullif(btrim(v_item.clave), ''), '');

  for v_fila in
    select s.id, s.cantidad, s.descripcion, pm.es_requisito
      from public.panol_obra_materiales_snapshot s
      left join public.panol_materiales pm on pm.id = s.material_id
     where s.purchase_request_item_id = v_item.purchase_request_item_id
       and public.panol_stock_movimiento_delta(
             s.source, s.estado, s.recepcion_estado,
             s.cantidad, s.cantidad_egresada) > 0
       for update of s
  loop
    -- Un material generico necesita que alguien elija el producto concreto
    -- antes de salir. Eso no se puede resolver desde el circuito, y frenar la
    -- salida de Torneria por una regla de panol seria peor: queda en el stock
    -- y avisa.
    if v_fila.es_requisito then
      raise notice 'Torneria: "%" queda en el stock de panol, falta elegir el producto concreto', v_fila.descripcion;
      continue;
    end if;

    update public.panol_obra_materiales_snapshot
       set estado            = 'egresado',
           obra_origen_id    = coalesce(obra_origen_id, obra_id),
           egreso_at         = coalesce(v_mov.fecha, now()),
           egreso_por        = auth.uid(),
           egreso_nota       = v_nota,
           retirado_por      = nullif(btrim(coalesce(v_mov.responsable, '')), ''),
           sector_destino    = 'Tornería',
           cantidad_egresada = coalesce(cantidad_egresada, 0) + greatest(coalesce(cantidad, 0), 0),
           updated_at        = now()
     where id = v_fila.id;
  end loop;

  return new;
end
$function$;
