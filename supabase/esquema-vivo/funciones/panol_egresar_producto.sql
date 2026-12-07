CREATE OR REPLACE FUNCTION public.panol_egresar_producto(p_material_id uuid DEFAULT NULL::uuid, p_descripcion text DEFAULT NULL::text, p_codigo text DEFAULT NULL::text, p_cantidad numeric DEFAULT 1, p_unidad text DEFAULT 'unidad'::text, p_sede text DEFAULT NULL::text, p_obra_id uuid DEFAULT NULL::uuid, p_destino_obra_id uuid DEFAULT NULL::uuid, p_nota text DEFAULT NULL::text, p_retirado_por text DEFAULT NULL::text, p_sector_destino text DEFAULT NULL::text, p_es_adicional boolean DEFAULT false, p_variante text DEFAULT NULL::text, p_producto_material_id uuid DEFAULT NULL::uuid, p_retiro jsonb DEFAULT NULL::jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_material public.panol_materiales%rowtype;
  v_material_id uuid;
  v_requisito_id uuid;
  v_id uuid;
  v_sede text := nullif(btrim(coalesce(p_sede, '')), '');
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_retirado text := nullif(btrim(coalesce(p_retirado_por, '')), '');
  v_sector text := nullif(btrim(coalesce(p_sector_destino, '')), '');
  v_firma jsonb;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if p_material_id is null then raise exception 'Elegir un producto del catalogo antes de egresarlo'; end if;
  if v_sede is null then raise exception 'Elegir la sede de origen'; end if;
  if coalesce(p_cantidad, 0) <= 0 then raise exception 'La cantidad debe ser mayor a cero'; end if;
  if not (public.is_panol_manager(v_uid) or public.can_receive_envio(v_sede, v_uid)) then
    raise exception 'Sin permiso para egresar producto';
  end if;
  -- Sin tarjeta no sale (salvo Pampa, Técnica o admin).
  v_firma := public.retiro_exigir_firma(p_retiro, v_sede);
  v_retirado := coalesce(v_retirado, v_firma ->> 'nombre');

  select r.material_id, r.requisito_material_id
    into v_material_id, v_requisito_id
    from public.panol_preparar_stock_producto(
      p_material_id, p_producto_material_id, p_variante,
      v_sede, p_obra_id, p_cantidad
    ) r;

  select * into v_material from public.panol_materiales where id = v_material_id;

  insert into public.panol_obra_materiales_snapshot(
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, unidad, proveedor, rubro,
    tipo, tipo_label, precio_unitario, moneda, notas, source,
    estado, recepcion_estado, recepcion_updated_at, stock_sede,
    stock_nota, egreso_at, egreso_por, egreso_nota, retirado_por,
    sector_destino, retirado_empleado_id, retiro_metodo, retiro_autorizacion_id, egreso_destino_obra_id, cantidad_egresada,
    es_adicional, variante, producto_asignado_at,
    producto_asignacion_origen
  ) values (
    p_obra_id, p_obra_id, v_material_id, v_requisito_id,
    v_material.descripcion, coalesce(v_material.codigo, nullif(btrim(coalesce(p_codigo, '')), '')),
    p_cantidad, coalesce(v_material.unidad_medida, nullif(btrim(coalesce(p_unidad, '')), ''), 'unidad'),
    v_material.proveedor, null, 'egreso_producto', 'Egreso manual',
    v_material.precio_unitario, v_material.moneda, v_nota, 'egreso_producto',
    'egresado', 'egresado', now(), v_sede, v_nota, now(), v_uid, v_nota,
    v_retirado, v_sector, nullif(v_firma ->> 'empleado_id', '')::uuid, v_firma ->> 'metodo_firma', nullif(v_firma ->> 'autorizacion_id', '')::uuid, p_destino_obra_id, p_cantidad,
    coalesce(p_es_adicional, false), null, now(),
    case when v_requisito_id <> v_material_id then 'panol' else null end
  ) returning id into v_id;

  return v_id;
end;
$function$;
