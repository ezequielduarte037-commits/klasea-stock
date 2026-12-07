CREATE OR REPLACE FUNCTION public.panol_guardar_configuracion_snapshot(p_snapshot_id uuid, p_producto_material_id uuid DEFAULT NULL::uuid, p_especificaciones jsonb DEFAULT '{}'::jsonb, p_origen text DEFAULT 'asignacion_obra'::text)
 RETURNS panol_obra_materiales_snapshot
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_row public.panol_obra_materiales_snapshot%rowtype;
  v_requisito uuid;
  v_producto uuid;
  v_specs jsonb := coalesce(p_especificaciones, '{}'::jsonb);
  v_bloqueado boolean;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not (public.is_panol_manager(v_uid) or public.is_panol_viewer(v_uid)) then
    raise exception 'Sin permisos para configurar productos de obra';
  end if;
  if jsonb_typeof(v_specs) <> 'object' then
    raise exception 'Las especificaciones deben ser un objeto';
  end if;

  select * into v_row
    from public.panol_obra_materiales_snapshot
   where id = p_snapshot_id
   for update;
  if not found then raise exception 'Item de obra no encontrado'; end if;

  v_requisito := coalesce(v_row.requisito_material_id, v_row.material_id);
  if v_requisito is null then raise exception 'El item no tiene requisito de matriz'; end if;
  v_producto := coalesce(p_producto_material_id, v_requisito);

  if p_producto_material_id is not null then
    if not exists (
      select 1
        from public.panol_materiales
       where id = p_producto_material_id
         and activo is distinct from false
         and es_requisito is distinct from true
    ) then
      raise exception 'El producto elegido no existe, esta inactivo o es otro requisito';
    end if;
  end if;

  v_bloqueado := (
    v_row.purchase_request_id is not null
    or v_row.panol_envio_id is not null
    or v_row.panol_envio_item_id is not null
    or coalesce(v_row.estado, 'pendiente') in ('comprado','en_panol','parcial','recibido','egresado')
    or coalesce(v_row.recepcion_estado, 'pendiente') in ('recibido','parcial')
  );

  if v_bloqueado
     and v_row.material_id is distinct from v_requisito
     and v_producto is distinct from v_row.material_id then
    raise exception 'El producto ya tiene compras o movimientos y no puede reemplazarse';
  end if;

  if p_producto_material_id is not null then
    insert into public.panol_requisito_productos (
      requisito_material_id, producto_material_id, origen, created_by
    ) values (
      v_requisito, p_producto_material_id, 'asignacion_obra', v_uid
    )
    on conflict (requisito_material_id, producto_material_id)
    do update set activo = true, updated_at = now();
  end if;

  perform set_config('app.audit_origin', coalesce(nullif(p_origen, ''), 'asignacion_obra'), true);
  perform set_config('app.audit_note', 'Producto y especificaciones configurados para la obra', true);

  update public.panol_obra_materiales_snapshot
     set requisito_material_id = v_requisito,
         material_id = v_producto,
         variante = null,
         especificaciones = v_specs,
         especificaciones_origen = coalesce(nullif(p_origen, ''), 'asignacion_obra'),
         producto_asignado_at = case when p_producto_material_id is null then null else now() end,
         producto_asignado_por = case when p_producto_material_id is null then null else v_uid end,
         producto_asignacion_origen = coalesce(nullif(p_origen, ''), 'asignacion_obra'),
         updated_at = now()
   where id = p_snapshot_id
   returning * into v_row;

  if v_row.purchase_request_item_id is not null then
    update public.purchase_request_items
       set material_id = v_producto,
           requisito_material_id = v_requisito,
           especificaciones = v_specs,
           catalog_source = 'panol',
           updated_at = now()
     where id = v_row.purchase_request_item_id;
  end if;

  update public.panol_envio_items
     set material_id = v_producto,
         requisito_material_id = v_requisito,
         especificaciones = v_specs,
         updated_at = now()
   where id = v_row.panol_envio_item_id
      or obra_snapshot_item_id = p_snapshot_id;

  return v_row;
end;
$function$;
