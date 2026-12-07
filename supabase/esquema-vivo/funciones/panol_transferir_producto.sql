CREATE OR REPLACE FUNCTION public.panol_transferir_producto(p_material_id uuid DEFAULT NULL::uuid, p_descripcion text DEFAULT NULL::text, p_codigo text DEFAULT NULL::text, p_cantidad numeric DEFAULT 1, p_unidad text DEFAULT 'unidad'::text, p_sede text DEFAULT NULL::text, p_obra_origen_id uuid DEFAULT NULL::uuid, p_obra_destino_id uuid DEFAULT NULL::uuid, p_nota text DEFAULT NULL::text, p_retirado_por text DEFAULT NULL::text, p_es_adicional boolean DEFAULT false, p_variante text DEFAULT NULL::text, p_producto_material_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_material public.panol_materiales%rowtype;
  v_material_id uuid;
  v_requisito_id uuid;
  v_sede text := nullif(btrim(coalesce(p_sede, '')), '');
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_retirado text := nullif(btrim(coalesce(p_retirado_por, '')), '');
  v_liberar boolean := p_obra_destino_id is null;
  v_egreso uuid;
  v_ingreso uuid;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if p_material_id is null then raise exception 'Elegir un producto del catalogo antes de transferirlo'; end if;
  if v_sede is null then raise exception 'Elegir la sede de origen'; end if;
  if p_obra_origen_id is null and p_obra_destino_id is null then raise exception 'Elegir una obra de origen o destino'; end if;
  if coalesce(p_cantidad, 0) <= 0 then raise exception 'La cantidad debe ser mayor a cero'; end if;
  if not (public.is_panol_manager(v_uid) or public.can_receive_envio(v_sede, v_uid)) then
    raise exception 'Sin permiso para transferir producto';
  end if;

  select r.material_id, r.requisito_material_id
    into v_material_id, v_requisito_id
    from public.panol_preparar_stock_producto(
      p_material_id, p_producto_material_id, p_variante,
      v_sede, p_obra_origen_id, p_cantidad
    ) r;
  select * into v_material from public.panol_materiales where id = v_material_id;

  insert into public.panol_obra_materiales_snapshot(
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, unidad, proveedor,
    tipo, tipo_label, precio_unitario, moneda, notas, source,
    estado, recepcion_estado, recepcion_updated_at, stock_sede,
    stock_nota, egreso_at, egreso_por, egreso_nota, retirado_por,
    egreso_destino_obra_id, cantidad_egresada, es_adicional,
    producto_asignado_at, producto_asignacion_origen
  ) values (
    p_obra_origen_id, p_obra_origen_id, v_material_id, v_requisito_id,
    v_material.descripcion, coalesce(v_material.codigo, nullif(btrim(coalesce(p_codigo, '')), '')),
    p_cantidad, coalesce(v_material.unidad_medida, nullif(btrim(coalesce(p_unidad, '')), ''), 'unidad'),
    v_material.proveedor, 'transferencia',
    case when v_liberar then 'Liberado de obra' else 'Transferencia a obra' end,
    v_material.precio_unitario, v_material.moneda, v_nota,
    'transferencia_egreso', 'egresado', 'egresado', now(), v_sede,
    v_nota, now(), v_uid, v_nota, v_retirado,
    p_obra_destino_id, p_cantidad, coalesce(p_es_adicional, false),
    now(), case when v_requisito_id <> v_material_id then 'panol' else null end
  ) returning id into v_egreso;

  insert into public.panol_obra_materiales_snapshot(
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, unidad, proveedor,
    tipo, tipo_label, precio_unitario, moneda, notas, source,
    estado, recepcion_estado, recepcion_updated_at, stock_sede,
    stock_nota, es_adicional, producto_asignado_at,
    producto_asignacion_origen
  ) values (
    p_obra_destino_id, p_obra_origen_id, v_material_id, v_requisito_id,
    v_material.descripcion, coalesce(v_material.codigo, nullif(btrim(coalesce(p_codigo, '')), '')),
    p_cantidad, coalesce(v_material.unidad_medida, nullif(btrim(coalesce(p_unidad, '')), ''), 'unidad'),
    v_material.proveedor,
    case when v_liberar then 'stock_general' else 'transferencia' end,
    case when v_liberar then 'Liberado a stock' else 'Transferencia recibida' end,
    v_material.precio_unitario, v_material.moneda, v_nota,
    'transferencia_ingreso', 'en_panol', 'recibido', now(), v_sede,
    v_nota, coalesce(p_es_adicional, false), now(),
    case when v_requisito_id <> v_material_id then 'panol' else null end
  ) returning id into v_ingreso;

  return jsonb_build_object('egreso_id', v_egreso, 'ingreso_id', v_ingreso);
end;
$function$;
