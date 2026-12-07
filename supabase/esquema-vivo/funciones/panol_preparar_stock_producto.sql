CREATE OR REPLACE FUNCTION public.panol_preparar_stock_producto(p_material_id uuid, p_producto_material_id uuid, p_variante text, p_sede text, p_obra_id uuid, p_cantidad numeric)
 RETURNS TABLE(material_id uuid, requisito_material_id uuid)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_entrada public.panol_materiales%rowtype;
  v_producto public.panol_materiales%rowtype;
  v_producto_id uuid := p_material_id;
  v_requisito_id uuid := p_material_id;
  v_disponible_producto numeric := 0;
  v_disponible_generico numeric := 0;
  v_reclasificar numeric := 0;
  v_nota text;
begin
  select * into v_entrada
    from public.panol_materiales
   where id = p_material_id
     and activo is distinct from false;
  if not found then raise exception 'Producto inexistente o inactivo'; end if;

  if v_entrada.es_requisito then
    v_requisito_id := v_entrada.id;
    v_producto_id := p_producto_material_id;

    if v_producto_id is null and nullif(btrim(coalesce(p_variante, '')), '') is not null then
      select rp.producto_material_id into v_producto_id
        from public.panol_requisito_productos rp
       where rp.requisito_material_id = v_requisito_id
         and rp.activo
         and lower(btrim(rp.variante_legacy)) = lower(btrim(p_variante))
       limit 1;
    end if;

    if v_producto_id is null then
      raise exception 'Elegir el producto concreto para % antes de confirmar', v_entrada.descripcion;
    end if;
    if not exists (
      select 1
        from public.panol_requisito_productos rp
       where rp.requisito_material_id = v_requisito_id
         and rp.producto_material_id = v_producto_id
         and rp.activo
    ) then
      raise exception 'El producto elegido no corresponde al requisito %', v_entrada.descripcion;
    end if;
  else
    if p_producto_material_id is not null and p_producto_material_id <> p_material_id then
      raise exception 'El producto elegido no coincide con el material del stock';
    end if;
    select coalesce((
      select rp.requisito_material_id
        from public.panol_requisito_productos rp
       where rp.producto_material_id = p_material_id
         and rp.activo
       order by rp.updated_at desc
       limit 1
    ), p_material_id) into v_requisito_id;
  end if;

  select * into v_producto
    from public.panol_materiales
   where id = v_producto_id
     and activo is distinct from false;
  if not found or v_producto.es_requisito then
    raise exception 'Elegir un producto concreto activo antes de confirmar';
  end if;

  -- Todos los flujos toman primero el lock del requisito y luego el producto.
  -- Esto evita que dos terminales asignen el mismo saldo generico a la vez.
  perform pg_advisory_xact_lock(hashtextextended(
    concat_ws('|', v_requisito_id::text, lower(coalesce(p_sede, '')), coalesce(p_obra_id::text, 'stock')), 0
  ));
  if v_producto_id <> v_requisito_id then
    perform pg_advisory_xact_lock(hashtextextended(
      concat_ws('|', v_producto_id::text, lower(coalesce(p_sede, '')), coalesce(p_obra_id::text, 'stock')), 0
    ));
  end if;

  v_disponible_producto := public.panol_stock_disponible_ubicacion(v_producto_id, p_sede, p_obra_id);
  if v_producto_id <> v_requisito_id then
    v_disponible_generico := public.panol_stock_disponible_ubicacion(v_requisito_id, p_sede, p_obra_id);
  end if;

  if p_cantidad > v_disponible_producto + v_disponible_generico + 0.000001 then
    raise exception 'Stock insuficiente. Disponible: %, solicitado: %',
      v_disponible_producto + v_disponible_generico, p_cantidad;
  end if;

  v_reclasificar := greatest(p_cantidad - v_disponible_producto, 0);
  if v_reclasificar > 0.000001 then
    v_nota := concat(
      'Reclasificacion al egresar: ', v_entrada.descripcion,
      ' -> ', v_producto.descripcion
    );

    insert into public.panol_obra_materiales_snapshot(
      obra_id, obra_origen_id, material_id, requisito_material_id,
      descripcion, codigo, cantidad, cantidad_egresada, unidad, proveedor,
      tipo, tipo_label, notas, source, estado, recepcion_estado,
      recepcion_updated_at, stock_sede, stock_nota, egreso_at, egreso_por,
      egreso_nota, producto_asignado_at, producto_asignacion_origen
    ) values (
      p_obra_id, p_obra_id, v_requisito_id, v_requisito_id,
      v_entrada.descripcion, v_entrada.codigo, v_reclasificar, v_reclasificar,
      coalesce(v_entrada.unidad_medida, 'unidad'), v_entrada.proveedor,
      'reclasificacion', 'Reclasificacion de requisito', v_nota,
      'reclasificacion_egreso', 'egresado', 'egresado', now(), p_sede,
      v_nota, now(), auth.uid(), v_nota, now(), 'panol_reclasificacion'
    );

    insert into public.panol_obra_materiales_snapshot(
      obra_id, obra_origen_id, material_id, requisito_material_id,
      descripcion, codigo, cantidad, unidad, proveedor,
      tipo, tipo_label, precio_unitario, moneda, notas, source,
      estado, recepcion_estado, recepcion_updated_at, stock_sede,
      stock_nota, producto_asignado_at, producto_asignacion_origen
    ) values (
      p_obra_id, p_obra_id, v_producto_id, v_requisito_id,
      v_producto.descripcion, v_producto.codigo, v_reclasificar,
      coalesce(v_producto.unidad_medida, v_entrada.unidad_medida, 'unidad'),
      v_producto.proveedor, 'reclasificacion', 'Producto concreto asignado',
      v_producto.precio_unitario, v_producto.moneda, v_nota,
      'reclasificacion_ingreso', 'en_panol', 'recibido', now(), p_sede,
      v_nota, now(), 'panol_reclasificacion'
    );
  end if;

  return query select v_producto_id, v_requisito_id;
end;
$function$;
