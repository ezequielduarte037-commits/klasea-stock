CREATE OR REPLACE FUNCTION public.panol_cierre_requisitos_sin_producto(p_cierre_id uuid)
 RETURNS TABLE(requisito_material_id uuid, descripcion text, codigo text, unidad text, cantidad numeric, productos_posibles bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_obra uuid;
begin
  if auth.uid() is null then raise exception 'Usuario no autenticado'; end if;

  select c.obra_id into v_obra
    from public.panol_obra_cierres c
   where c.id = p_cierre_id;
  if not found then raise exception 'No se encontro la revision'; end if;

  return query
  select
    m.id,
    m.descripcion,
    m.codigo,
    coalesce(m.unidad_medida, 'unidad'),
    round(sum(public.panol_stock_movimiento_delta(
      s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
    ))::numeric, 3) as cantidad,
    (
      select count(*)
        from public.panol_requisito_productos rp
        join public.panol_materiales producto
          on producto.id = rp.producto_material_id
         and producto.activo is distinct from false
         and producto.es_requisito is distinct from true
       where rp.requisito_material_id = m.id
         and rp.activo
    ) as productos_posibles
  from public.panol_obra_materiales_snapshot s
  join public.panol_materiales m
    on m.id = s.material_id
   and m.es_requisito
  where s.obra_id = v_obra
    and not public.panol_cierre_snapshot_anulado(
      s.notas, s.egreso_nota, s.source, s.stock_nota
    )
  group by m.id, m.descripcion, m.codigo, m.unidad_medida
  having sum(public.panol_stock_movimiento_delta(
    s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
  )) > 0.0001
  order by m.descripcion, m.id;
end;
$function$;
