CREATE OR REPLACE FUNCTION public.consumibles_crear(p_id uuid, p_descripcion text, p_unidad text DEFAULT 'unidad'::text, p_categoria_id uuid DEFAULT NULL::uuid, p_proveedor text DEFAULT NULL::text, p_ubicacion text DEFAULT NULL::text, p_config jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_desc text := nullif(btrim(coalesce(p_descripcion, '')), '');
  v_unidad text := coalesce(nullif(btrim(coalesce(p_unidad, '')), ''), 'unidad');
  v_categoria uuid := p_categoria_id;
  v_cfg public.consumibles_config;
begin
  if not public.panol_es_operador_solicitudes(auth.uid()) then
    raise exception 'Sin permiso para dar de alta consumibles';
  end if;
  if p_id is null then
    raise exception 'Falta el id del consumible nuevo';
  end if;
  if v_desc is null then
    raise exception 'Falta la descripción';
  end if;

  -- Reintento: si ya se creó, no se duplica.
  if not exists (select 1 from public.panol_materiales where id = p_id) then
    if v_categoria is null then
      select c.id into v_categoria
        from public.panol_categorias c
       where translate(lower(btrim(coalesce(c.nombre, ''))), 'áéíóúü', 'aeiouu')
             in ('sin categoria', 'a asignar', 'varios', 'otros', 'general')
       order by c.orden nulls last, c.nombre nulls last
       limit 1;
    end if;
    if v_categoria is null then
      raise exception 'No hay un rubro "Sin categoría" ni "A asignar": elegí el rubro';
    end if;

    insert into public.panol_materiales (
      id, descripcion, unidad_medida, categoria_id, proveedor, ubicacion,
      es_consumible, origen, revisado, activo
    )
    values (
      p_id, v_desc, v_unidad, v_categoria, nullif(btrim(coalesce(p_proveedor, '')), ''),
      nullif(upper(btrim(coalesce(p_ubicacion, ''))), ''),
      true, 'consumibles', false, true
    );
  end if;

  insert into public.consumibles_config (
    material_id, forma_entrega, unidad_entrega, proveedor_nombre, proveedor_codigo,
    unidad_compra, factor_compra, lote_compra, costo_unitario_ars, costo_lista_item_id,
    costo_actualizado_at
  )
  select
    p_id,
    coalesce(r.forma_entrega, 'unidad'),
    coalesce(r.unidad_entrega, v_unidad),
    r.proveedor_nombre, r.proveedor_codigo, r.unidad_compra, r.factor_compra,
    r.lote_compra, r.costo_unitario_ars, r.costo_lista_item_id,
    case when r.costo_unitario_ars is not null then now() end
  from jsonb_populate_record(null::public.consumibles_config, coalesce(p_config, '{}'::jsonb)) r
  on conflict (material_id) do nothing;

  select * into v_cfg from public.consumibles_config where material_id = p_id;
  return jsonb_build_object('material_id', p_id, 'codigo_etiqueta', v_cfg.codigo_etiqueta, 'config', to_jsonb(v_cfg));
end;
$function$;
