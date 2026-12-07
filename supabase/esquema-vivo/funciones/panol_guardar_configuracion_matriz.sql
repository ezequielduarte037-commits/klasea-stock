CREATE OR REPLACE FUNCTION public.panol_guardar_configuracion_matriz(p_requisito_material_id uuid, p_modelo text, p_producto_material_id uuid DEFAULT NULL::uuid, p_especificaciones jsonb DEFAULT '{}'::jsonb, p_aplicar_obras_existentes boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_modelo text := regexp_replace(regexp_replace(upper(trim(coalesce(p_modelo, ''))), '[^A-Z0-9]+', '', 'g'), '^K', '');
  v_specs jsonb := coalesce(p_especificaciones, '{}'::jsonb);
  v_total integer := 0;
  v_actualizadas integer := 0;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not (public.is_panol_manager(v_uid) or public.is_panol_viewer(v_uid)) then
    raise exception 'Sin permisos para configurar la matriz';
  end if;
  if p_requisito_material_id is null or v_modelo = '' then
    raise exception 'Falta el requisito o la linea';
  end if;
  if jsonb_typeof(v_specs) <> 'object' then
    raise exception 'Las especificaciones deben ser un objeto';
  end if;
  if not exists (
    select 1 from public.panol_material_modelo
     where material_id = p_requisito_material_id
       and regexp_replace(regexp_replace(upper(modelo), '[^A-Z0-9]+', '', 'g'), '^K', '') = v_modelo
       and coalesce(variante, 'standard') = 'standard'
  ) then
    raise exception 'El requisito no integra la matriz de esa linea';
  end if;

  if p_producto_material_id is not null then
    if not exists (
      select 1 from public.panol_materiales
       where id = p_producto_material_id
         and activo is distinct from false
         and es_requisito is distinct from true
    ) then
      raise exception 'El producto elegido no existe, esta inactivo o es otro requisito';
    end if;

    insert into public.panol_requisito_productos (
      requisito_material_id, producto_material_id, origen, created_by
    ) values (
      p_requisito_material_id, p_producto_material_id, 'manual', v_uid
    )
    on conflict (requisito_material_id, producto_material_id)
    do update set activo = true, updated_at = now();
  end if;

  update public.panol_material_modelo
     set producto_predeterminado_id = p_producto_material_id,
         especificaciones_defecto = v_specs
   where material_id = p_requisito_material_id
     and regexp_replace(regexp_replace(upper(modelo), '[^A-Z0-9]+', '', 'g'), '^K', '') = v_modelo
     and coalesce(variante, 'standard') = 'standard';

  select count(*) into v_total
    from public.panol_obra_materiales_snapshot s
   where coalesce(s.requisito_material_id, s.material_id) = p_requisito_material_id
     and lower(coalesce(s.source, 'matriz')) = 'matriz'
     and coalesce(s.es_adicional, false) = false
     and public.panol_modelo_de_obra(s.obra_id) = v_modelo;

  if p_aplicar_obras_existentes then
    perform set_config('app.audit_origin', 'matriz_linea', true);
    perform set_config('app.audit_note', 'Producto y especificaciones heredados desde la matriz de linea', true);

    update public.panol_obra_materiales_snapshot s
       set requisito_material_id = p_requisito_material_id,
           material_id = coalesce(p_producto_material_id, p_requisito_material_id),
           variante = null,
           especificaciones = v_specs,
           especificaciones_origen = 'matriz_linea',
           producto_asignado_at = case when p_producto_material_id is null then null else now() end,
           producto_asignado_por = case when p_producto_material_id is null then null else v_uid end,
           producto_asignacion_origen = 'matriz_linea',
           updated_at = now()
     where coalesce(s.requisito_material_id, s.material_id) = p_requisito_material_id
       and lower(coalesce(s.source, 'matriz')) = 'matriz'
       and coalesce(s.es_adicional, false) = false
       and public.panol_modelo_de_obra(s.obra_id) = v_modelo
       and s.purchase_request_id is null
       and s.panol_envio_id is null
       and s.panol_envio_item_id is null
       and coalesce(s.estado, 'pendiente') = 'pendiente'
       and coalesce(s.recepcion_estado, 'pendiente') = 'pendiente';
    get diagnostics v_actualizadas = row_count;
  end if;

  return jsonb_build_object(
    'modelo', v_modelo,
    'obras_total', v_total,
    'obras_actualizadas', v_actualizadas,
    'obras_omitidas', case when p_aplicar_obras_existentes then greatest(v_total - v_actualizadas, 0) else 0 end
  );
end;
$function$;
