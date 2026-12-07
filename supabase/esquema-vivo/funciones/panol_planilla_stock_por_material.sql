CREATE OR REPLACE FUNCTION public.panol_planilla_stock_por_material()
 RETURNS TABLE(material_id uuid, libre numeric, reservado numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with filas as (
    select s.material_id,
           s.obra_id,
           lower(btrim(coalesce(s.source, ''))) as src,
           s.estado,
           btrim(coalesce(s.recepcion_estado, '')) as rec,
           s.cantidad,
           s.cantidad_egresada
      from public.panol_obra_materiales_snapshot s
     where s.material_id is not null
  ), deltas as (
    select material_id, obra_id,
           case
             when src = 'ajuste_ubicacion' then 0
             when estado in ('en_panol', 'recibido', 'parcial')
              and (rec in ('recibido', 'parcial')
                   or src in ('stock_general', 'remito', 'transferencia_ingreso', 'ajuste_ingreso', 'reclasificacion_ingreso')
                   or src like 'stock\_%'
                   or src like 'transferencia_ingreso%')
               then coalesce(cantidad, 0)
             when src like 'egreso%'
               or src like 'transferencia_egreso%'
               or src in ('reclasificacion_egreso', 'conteo_fisico_reversion')
               then -abs(coalesce(cantidad_egresada, 0))
             else 0
           end as delta
      from filas
  )
  select material_id,
         coalesce(sum(delta) filter (where obra_id is null), 0) as libre,
         coalesce(sum(delta) filter (where obra_id is not null), 0) as reservado
    from deltas
   where delta <> 0
   group by material_id;
$function$;
