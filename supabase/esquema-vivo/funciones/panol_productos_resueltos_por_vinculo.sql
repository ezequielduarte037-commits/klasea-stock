CREATE OR REPLACE FUNCTION public.panol_productos_resueltos_por_vinculo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare g record;
begin
  for g in
    select n.material_id,array_agg(distinct coalesce(nullif(n.stock_sede,''),e.sede)) as sedes
    from nuevos n join anteriores o on o.id=n.id
    join public.panol_materiales m on m.id=n.material_id
    left join public.profiles creador on creador.id=m.created_by
    left join public.panol_envios e on e.id=n.panol_envio_id
    where o.material_id is null and o.requisito_material_id is null and n.material_id is not null
      and m.es_requisito is not true and m.activo is not false
      -- Una ficha provisional antigua sigue pendiente hasta la confirmación de Técnica.
      and (m.revisado is true or creador.role::text is distinct from 'panol')
      and nullif(btrim(o.descripcion),'') is not null and coalesce(o.source,'')<>'ajuste_ubicacion'
      and lower(concat_ws(' ',o.notas,o.egreso_nota,o.source,o.recepcion_nota,o.stock_nota)) not like '%[anulado]%'
      and (o.estado='egresado' or o.source like 'egreso%' or o.source like 'transferencia_egreso%'
        or o.source in ('reclasificacion_egreso','conteo_fisico_reversion')
        or (o.estado in ('en_panol','recibido','parcial') and (
          o.recepcion_estado in ('recibido','parcial') or o.source in ('remito','transferencia_ingreso','ajuste_ingreso','reclasificacion_ingreso')
          or left(o.source,6)='stock_' or o.source like 'transferencia_ingreso%')))
    group by n.material_id
  loop
    perform public.panol_avisar_producto_resuelto(g.material_id,g.sedes);
  end loop;
  return null;
end;
$function$;
