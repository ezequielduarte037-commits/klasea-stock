CREATE OR REPLACE FUNCTION public.compras_crear_pedido_proveedor(p_material_ids uuid[], p_proveedor text DEFAULT NULL::text, p_auto boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_pedido_id uuid;
  v_obras uuid[];
  v_multi boolean;
  v_titulo text;
  v_items int := 0;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if p_material_ids is null or array_length(p_material_ids, 1) is null then
    raise exception 'Seleccioná al menos un material';
  end if;

  select array_agg(distinct e.obra_id)
    into v_obras
    from public.obra_compra_etapa_materiales m
    join public.obra_compra_etapas e
      on e.id = m.obra_compra_etapa_id
   where m.id = any(p_material_ids);

  v_multi := coalesce(array_length(v_obras, 1), 0) > 1;
  v_titulo := case
    when p_proveedor is not null then 'Compra a ' || p_proveedor
    else 'Compra por etapa'
  end;

  if v_multi then
    v_titulo := v_titulo || format(' · %s obras', array_length(v_obras, 1));
  end if;

  insert into public.pedidos_produccion (
    obra_id,
    titulo,
    obra_codigo,
    estado,
    proveedor,
    multi_obra,
    generado_auto,
    created_by
  )
  values (
    case when v_multi then null else v_obras[1] end,
    v_titulo,
    case
      when v_multi then null
      else (select codigo from public.produccion_obras where id = v_obras[1])
    end,
    'pendiente',
    p_proveedor,
    v_multi,
    coalesce(p_auto, false),
    v_uid
  )
  returning id into v_pedido_id;

  insert into public.pedidos_produccion_items (
    pedido_id,
    material_id,
    descripcion,
    codigo,
    cantidad,
    unidad,
    notas,
    orden,
    estado,
    origen_proceso_id,
    origen_tarea_id,
    origen_etapa_nombre,
    origen_tarea_nombre,
    origen_compra_etapa_id,
    origen_compra_etapa_nombre,
    obra_id,
    obra_codigo
  )
  select
    v_pedido_id,
    m.material_id,
    coalesce(pm.descripcion, 'Material'),
    pm.codigo,
    m.cantidad,
    coalesce(m.unidad, pm.unidad_medida),
    m.notas,
    row_number() over (order by o.codigo, e.orden, m.orden),
    'pendiente',
    m.linea_proceso_id,
    m.linea_proceso_tarea_id,
    lp.nombre,
    lpt.nombre,
    e.id,
    e.nombre,
    e.obra_id,
    o.codigo
  from public.obra_compra_etapa_materiales m
  join public.obra_compra_etapas e
    on e.id = m.obra_compra_etapa_id
  left join public.produccion_obras o
    on o.id = e.obra_id
  left join public.panol_materiales pm
    on pm.id = m.material_id
  left join public.linea_procesos lp
    on lp.id = m.linea_proceso_id
  left join public.linea_proceso_tareas lpt
    on lpt.id = m.linea_proceso_tarea_id
  where m.id = any(p_material_ids);

  get diagnostics v_items = row_count;

  insert into public.pedido_produccion_etapas (
    pedido_id,
    obra_compra_etapa_id
  )
  select distinct
    v_pedido_id,
    e.id
  from public.obra_compra_etapa_materiales m
  join public.obra_compra_etapas e
    on e.id = m.obra_compra_etapa_id
  where m.id = any(p_material_ids)
  on conflict do nothing;

  update public.obra_compra_etapas
     set estado = 'en_compra'
   where id in (
     select distinct e.id
       from public.obra_compra_etapa_materiales m
       join public.obra_compra_etapas e
         on e.id = m.obra_compra_etapa_id
      where m.id = any(p_material_ids)
   )
     and estado = 'pendiente';

  return jsonb_build_object(
    'ok', true,
    'pedido_id', v_pedido_id,
    'items', v_items,
    'obras', coalesce(array_length(v_obras, 1), 0),
    'multi_obra', v_multi
  );
end;
$function$;
