CREATE OR REPLACE FUNCTION public.panol_cierre_recalcular_cabecera(p_cierre_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.panol_obra_cierres c
     set items_total = coalesce(s.total, 0),
         items_pendientes = coalesce(s.pendientes, 0)
    from (
      select
        count(*)::int as total,
        count(*) filter (
          where i.estado in ('pendiente', 'parcial')
             or coalesce(i.cantidad_pendiente, 0) > 0.0001
        )::int as pendientes
      from public.panol_obra_cierre_items i
      join public.panol_materiales m
        on m.id = i.material_id
       and m.es_requisito is distinct from true
      where i.cierre_id = p_cierre_id
        and i.tipo_origen = 'reservado'
        and (
          coalesce(i.cantidad_reservada, 0) > 0.0001
          or coalesce(i.cantidad_recibida, 0) > 0.0001
          or coalesce(i.cantidad_aclaracion, 0) > 0.0001
          or coalesce(i.cantidad_utilizada, 0) > 0.0001
        )
    ) s
   where c.id = p_cierre_id
     and c.estado <> 'conciliada';

  -- Los requisitos genericos no generan un renglon liberable, pero cuentan
  -- como pendientes para que la lista de obras no muestre una revision lista.
  update public.panol_obra_cierres c
     set items_total = c.items_total + coalesce(g.total, 0),
         items_pendientes = c.items_pendientes + coalesce(g.total, 0)
    from (
      select count(*)::int as total
      from (
        select s.material_id
        from public.panol_obra_materiales_snapshot s
        join public.panol_materiales m
          on m.id = s.material_id
         and m.es_requisito
        where s.obra_id = (
          select cierre.obra_id
            from public.panol_obra_cierres cierre
           where cierre.id = p_cierre_id
        )
          and not public.panol_cierre_snapshot_anulado(
            s.notas, s.egreso_nota, s.source, s.stock_nota
          )
        group by s.material_id
        having sum(public.panol_stock_movimiento_delta(
          s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
        )) > 0.0001
      ) pendientes_genericos
    ) g
   where c.id = p_cierre_id
     and c.estado <> 'conciliada';
end;
$function$;
