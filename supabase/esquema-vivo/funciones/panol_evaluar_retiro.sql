CREATE OR REPLACE FUNCTION public.panol_evaluar_retiro(p_empleado_id uuid, p_material_ids uuid[])
 RETURNS TABLE(material_id uuid, estado text, motivo text)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with empleado as (
    select e.id, e.nombre, e.oficio_id
      from public.rrhh_empleados e
     where e.id = p_empleado_id
  ),
  asignaciones as (
    select eo.obra_id
      from public.rrhh_empleado_obras eo
     where eo.empleado_id = p_empleado_id
       and eo.desde <= current_date
       and (eo.hasta is null or eo.hasta >= current_date)
  ),
  -- Oficio del empleado; si alguna asignacion trae override, tambien cuenta.
  oficios_persona as (
    select oficio_id from empleado where oficio_id is not null
    union
    select eo.oficio_id
      from public.rrhh_empleado_obras eo
     where eo.empleado_id = p_empleado_id
       and eo.oficio_id is not null
       and eo.desde <= current_date
       and (eo.hasta is null or eo.hasta >= current_date)
  ),
  categorias_ok as (
    select distinct oc.categoria_id
      from public.rrhh_oficio_categorias oc
     where oc.oficio_id in (select oficio_id from oficios_persona)
  ),
  mats as (
    select m.id,
           array_remove(
             array[m.categoria_id] || coalesce(
               array(select mc.categoria_id
                       from public.panol_material_categorias mc
                      where mc.material_id = m.id), '{}'::uuid[]),
             null
           ) as categorias
      from public.panol_materiales m
     where m.id = any(p_material_ids)
  ),
  obras_material as (
    select s.material_id, array_agg(distinct s.obra_id) as obras
      from public.panol_obra_materiales_snapshot s
     where s.material_id = any(p_material_ids)
       and s.obra_id is not null
       and coalesce(s.estado, '') <> 'egresado'
     group by s.material_id
  )
  select
    mats.id as material_id,
    case
      when not exists (select 1 from empleado) then 'sin_datos'
      -- Si el material esta asignado a obras y ninguna es suya.
      when om.obras is not null
       and exists (select 1 from asignaciones)
       and not exists (select 1 from asignaciones a where a.obra_id = any(om.obras))
        then 'otra_obra'
      -- Si su oficio tiene categorias definidas y esta no esta entre ellas.
      when exists (select 1 from categorias_ok)
       and not exists (select 1 from categorias_ok c where c.categoria_id = any(mats.categorias))
        then 'otro_oficio'
      else 'ok'
    end as estado,
    case
      when not exists (select 1 from empleado) then 'No se reconoce al empleado.'
      when om.obras is not null
       and exists (select 1 from asignaciones)
       and not exists (select 1 from asignaciones a where a.obra_id = any(om.obras))
        then 'Este material esta asignado a otra obra.'
      when exists (select 1 from categorias_ok)
       and not exists (select 1 from categorias_ok c where c.categoria_id = any(mats.categorias))
        then 'Este material no es del oficio del empleado.'
      else null
    end as motivo
  from mats
  left join obras_material om on om.material_id = mats.id;
$function$;
