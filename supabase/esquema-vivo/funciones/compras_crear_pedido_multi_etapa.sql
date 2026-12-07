CREATE OR REPLACE FUNCTION public.compras_crear_pedido_multi_etapa(p_obra_id uuid, p_material_ids uuid[], p_proveedor text DEFAULT NULL::text, p_auto boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_pedido_id uuid;
  v_proveedor text;
  v_obra_codigo text;
  v_etapas_nombre text;
  v_total integer := 0;
  v_etapas integer := 0;
  v_proveedores integer := 0;
begin
  if v_actor is null and not p_auto then
    raise exception 'Se necesita una sesión válida para crear el pedido.';
  end if;
  if p_obra_id is null then
    raise exception 'Falta la obra.';
  end if;
  if coalesce(array_length(p_material_ids, 1), 0) = 0 then
    return jsonb_build_object('created', false, 'reason', 'sin_materiales');
  end if;

  perform pg_advisory_xact_lock(hashtextextended('compras-pedido:' || p_obra_id::text, 0));

  select
    count(*),
    count(distinct coalesce(nullif(btrim(pm.proveedor), ''), 'Sin proveedor')),
    min(coalesce(nullif(btrim(pm.proveedor), ''), 'Sin proveedor')),
    min(o.codigo),
    string_agg(distinct e.nombre, ' + ' order by e.nombre)
  into v_total, v_proveedores, v_proveedor, v_obra_codigo, v_etapas_nombre
  from public.obra_compra_etapa_materiales m
  join public.obra_compra_etapas e on e.id = m.obra_compra_etapa_id
  join public.produccion_obras o on o.id = e.obra_id
  join public.panol_materiales pm on pm.id = m.material_id
  where m.id = any(p_material_ids)
    and e.obra_id = p_obra_id
    and e.estado not in ('completa', 'cancelada')
    and coalesce(m.cantidad, 0) > 0
    and (
      nullif(btrim(p_proveedor), '') is null
      or lower(coalesce(nullif(btrim(pm.proveedor), ''), 'Sin proveedor'))
         = lower(btrim(p_proveedor))
    )
    and not exists (
      select 1
      from public.pedidos_produccion_items pi
      join public.pedidos_produccion pp on pp.id = pi.pedido_id
      where pi.origen_etapa_material_id = m.id
        and pi.estado <> 'cancelado'
        and pp.estado <> 'cancelado'
    );

  if v_total = 0 then
    return jsonb_build_object('created', false, 'reason', 'ya_incluidos');
  end if;
  if v_proveedores > 1 then
    raise exception 'Un pedido debe corresponder a un solo proveedor.';
  end if;

  insert into public.pedidos_produccion (
    obra_id,
    titulo,
    obra_codigo,
    etapa_nombre,
    proveedor,
    estado,
    auto_generado,
    created_by
  )
  values (
    p_obra_id,
    v_proveedor || ' — ' || coalesce(v_obra_codigo, 'obra'),
    v_obra_codigo,
    v_etapas_nombre,
    v_proveedor,
    'pendiente',
    p_auto,
    v_actor
  )
  returning id into v_pedido_id;

  insert into public.pedido_produccion_etapas (pedido_id, obra_compra_etapa_id)
  select distinct v_pedido_id, m.obra_compra_etapa_id
  from public.obra_compra_etapa_materiales m
  join public.obra_compra_etapas e on e.id = m.obra_compra_etapa_id
  join public.panol_materiales pm on pm.id = m.material_id
  where m.id = any(p_material_ids)
    and e.obra_id = p_obra_id
    and coalesce(m.cantidad, 0) > 0
    and lower(coalesce(nullif(btrim(pm.proveedor), ''), 'Sin proveedor'))
        = lower(v_proveedor)
    and not exists (
      select 1
      from public.pedidos_produccion_items pi
      join public.pedidos_produccion pp on pp.id = pi.pedido_id
      where pi.origen_etapa_material_id = m.id
        and pi.estado <> 'cancelado'
        and pp.estado <> 'cancelado'
    )
  on conflict do nothing;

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
    origen_etapa_nombre,
    obra_compra_etapa_id,
    origen_etapa_material_id,
    origen_compra_etapa_nombre,
    proveedor
  )
  select
    v_pedido_id,
    m.material_id,
    coalesce(pm.descripcion, 'Material'),
    pm.codigo,
    m.cantidad,
    coalesce(nullif(m.unidad, ''), pm.unidad_medida),
    m.notas,
    row_number() over (order by e.orden, m.orden, pm.descripcion) - 1,
    'pendiente',
    m.linea_proceso_id,
    lp.nombre,
    e.id,
    m.id,
    e.nombre,
    v_proveedor
  from public.obra_compra_etapa_materiales m
  join public.obra_compra_etapas e on e.id = m.obra_compra_etapa_id
  join public.panol_materiales pm on pm.id = m.material_id
  left join public.linea_procesos lp on lp.id = m.linea_proceso_id
  where m.id = any(p_material_ids)
    and e.obra_id = p_obra_id
    and e.estado not in ('completa', 'cancelada')
    and coalesce(m.cantidad, 0) > 0
    and lower(coalesce(nullif(btrim(pm.proveedor), ''), 'Sin proveedor'))
        = lower(v_proveedor)
    and not exists (
      select 1
      from public.pedidos_produccion_items pi
      join public.pedidos_produccion pp on pp.id = pi.pedido_id
      where pi.origen_etapa_material_id = m.id
        and pi.estado <> 'cancelado'
        and pp.estado <> 'cancelado'
    );

  get diagnostics v_total = row_count;

  if v_total = 0 then
    delete from public.pedidos_produccion where id = v_pedido_id;
    return jsonb_build_object('created', false, 'reason', 'ya_incluidos');
  end if;

  select count(*) into v_etapas
  from public.pedido_produccion_etapas pe
  where pe.pedido_id = v_pedido_id;

  update public.obra_compra_etapas e
  set estado = 'en_compra'
  where exists (
    select 1
    from public.pedido_produccion_etapas pe
    where pe.pedido_id = v_pedido_id
      and pe.obra_compra_etapa_id = e.id
  )
    and e.estado not in ('completa', 'cancelada');

  return jsonb_build_object(
    'created', true,
    'pedido_id', v_pedido_id,
    'items', v_total,
    'etapas', v_etapas,
    'proveedor', v_proveedor
  );
end;
$function$;
