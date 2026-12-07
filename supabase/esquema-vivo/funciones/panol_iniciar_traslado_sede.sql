CREATE OR REPLACE FUNCTION public.panol_iniciar_traslado_sede(p_material_id uuid, p_cantidad numeric, p_sede_origen text, p_sede_destino text, p_obra_id uuid DEFAULT NULL::uuid, p_nota text DEFAULT NULL::text, p_variante text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_material_id uuid;
  v_requisito_id uuid;
  v_material public.panol_materiales%rowtype;
  v_traslado_id uuid;
  v_egreso_id uuid;
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if p_sede_origen not in ('Pampa', 'Chubut')
     or p_sede_destino not in ('Pampa', 'Chubut')
     or p_sede_origen = p_sede_destino then
    raise exception 'Elegí dos sedes distintas y válidas';
  end if;
  if not public.can_receive_envio(p_sede_origen, v_uid) then
    raise exception 'Tu cuenta no puede despachar desde %', p_sede_origen;
  end if;
  if p_material_id is null or coalesce(p_cantidad, 0) <= 0 then
    raise exception 'Elegí un producto y una cantidad mayor a cero';
  end if;

  -- Resuelve el SKU concreto y bloquea el saldo del par sede/obra. También
  -- evita que dos operadores despachen a la vez la misma existencia.
  select preparado.material_id, preparado.requisito_material_id
    into v_material_id, v_requisito_id
    from public.panol_preparar_stock_producto(
      p_material_id, null, p_variante, p_sede_origen, p_obra_id, p_cantidad
    ) preparado;
  select * into v_material from public.panol_materiales where id = v_material_id;
  if not found or v_material.es_requisito then
    raise exception 'Elegí un producto concreto del catálogo';
  end if;

  insert into public.panol_traslados_sede (
    material_id, requisito_material_id, obra_id, cantidad,
    sede_origen, sede_destino, nota, creado_por
  ) values (
    v_material_id, v_requisito_id, p_obra_id, p_cantidad,
    p_sede_origen, p_sede_destino, v_nota, v_uid
  ) returning id into v_traslado_id;

  insert into public.panol_obra_materiales_snapshot (
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, cantidad_egresada, unidad, proveedor,
    tipo, tipo_label, notas, source, estado, recepcion_estado,
    recepcion_updated_at, stock_sede, stock_nota, egreso_at, egreso_por,
    egreso_nota, panol_traslado_sede_id
  ) values (
    p_obra_id, p_obra_id, v_material_id, v_requisito_id,
    v_material.descripcion, v_material.codigo, p_cantidad, p_cantidad,
    coalesce(v_material.unidad_medida, 'unidad'), v_material.proveedor,
    'traslado_sede', 'Traslado a ' || p_sede_destino, v_nota,
    'transferencia_egreso_sede', 'egresado', 'egresado',
    now(), p_sede_origen, p_sede_origen || ' → ' || p_sede_destino,
    now(), v_uid, v_nota, v_traslado_id
  ) returning id into v_egreso_id;

  update public.panol_traslados_sede
     set egreso_snapshot_id = v_egreso_id
   where id = v_traslado_id;
  return v_traslado_id;
end;
$function$;
