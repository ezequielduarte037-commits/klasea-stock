CREATE OR REPLACE FUNCTION public.panol_cierre_identificar_producto(p_cierre_id uuid, p_requisito_material_id uuid, p_producto_material_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cierre public.panol_obra_cierres%rowtype;
  v_requisito public.panol_materiales%rowtype;
  v_producto public.panol_materiales%rowtype;
  v_saldo record;
  v_total numeric := 0;
  v_nota text;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.panol_cierre_puede_operar(v_uid) then
    raise exception 'Sin permiso para identificar productos del cierre';
  end if;

  select * into v_cierre
    from public.panol_obra_cierres
   where id = p_cierre_id
   for update;
  if not found then raise exception 'No se encontro la revision'; end if;
  if v_cierre.estado = 'conciliada' then
    raise exception 'La revision ya esta cerrada';
  end if;

  select * into v_requisito
    from public.panol_materiales
   where id = p_requisito_material_id
     and es_requisito;
  if not found then raise exception 'El item elegido no es un requisito de matriz'; end if;

  select * into v_producto
    from public.panol_materiales
   where id = p_producto_material_id
     and activo is distinct from false
     and es_requisito is distinct from true;
  if not found then raise exception 'Elegir un producto concreto activo'; end if;

  if not exists (
    select 1
      from public.panol_requisito_productos rp
     where rp.requisito_material_id = p_requisito_material_id
       and rp.producto_material_id = p_producto_material_id
       and rp.activo
  ) then
    raise exception 'El producto elegido no corresponde al requisito %', v_requisito.descripcion;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(
    concat_ws('|', v_cierre.obra_id::text, p_requisito_material_id::text, 'cierre_producto'), 0
  ));

  -- La reclasificacion se hace por sede para conservar la ubicacion real. La
  -- salida generica y la entrada concreta tienen el mismo valor y se compensan.
  for v_saldo in
    select
      nullif(btrim(coalesce(s.stock_sede, e.sede, '')), '') as sede,
      round(sum(public.panol_stock_movimiento_delta(
        s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
      ))::numeric, 3) as cantidad
    from public.panol_obra_materiales_snapshot s
    left join public.panol_envios e on e.id = s.panol_envio_id
    where s.obra_id = v_cierre.obra_id
      and s.material_id = p_requisito_material_id
      and not public.panol_cierre_snapshot_anulado(
        s.notas, s.egreso_nota, s.source, s.stock_nota
      )
    group by 1
    having sum(public.panol_stock_movimiento_delta(
      s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
    )) > 0.0001
  loop
    v_nota := concat(
      'Identificacion en cierre de obra: ', v_requisito.descripcion,
      ' -> ', v_producto.descripcion
    );

    insert into public.panol_obra_materiales_snapshot (
      obra_id, obra_origen_id, material_id, requisito_material_id,
      descripcion, codigo, cantidad, cantidad_egresada, unidad, proveedor,
      tipo, tipo_label, notas, source, estado, recepcion_estado,
      recepcion_updated_at, stock_sede, stock_nota, egreso_at, egreso_por,
      egreso_nota, producto_asignado_at, producto_asignado_por,
      producto_asignacion_origen
    ) values (
      v_cierre.obra_id, v_cierre.obra_id, v_requisito.id, v_requisito.id,
      v_requisito.descripcion, v_requisito.codigo, v_saldo.cantidad,
      v_saldo.cantidad, coalesce(v_requisito.unidad_medida, 'unidad'),
      v_requisito.proveedor, 'reclasificacion', 'Identificacion de sobrante',
      v_nota, 'reclasificacion_egreso', 'egresado', 'egresado', now(),
      v_saldo.sede, v_nota, now(), v_uid, v_nota, now(), v_uid,
      'panol_reclasificacion'
    );

    insert into public.panol_obra_materiales_snapshot (
      obra_id, obra_origen_id, material_id, requisito_material_id,
      descripcion, codigo, cantidad, unidad, proveedor,
      tipo, tipo_label, precio_unitario, moneda, notas, source,
      estado, recepcion_estado, recepcion_updated_at, stock_sede,
      stock_nota, producto_asignado_at, producto_asignado_por,
      producto_asignacion_origen
    ) values (
      v_cierre.obra_id, v_cierre.obra_id, v_producto.id, v_requisito.id,
      v_producto.descripcion, v_producto.codigo, v_saldo.cantidad,
      coalesce(v_producto.unidad_medida, v_requisito.unidad_medida, 'unidad'),
      v_producto.proveedor, 'reclasificacion', 'Producto concreto identificado',
      v_producto.precio_unitario, v_producto.moneda, v_nota,
      'reclasificacion_ingreso', 'en_panol', 'recibido', now(),
      v_saldo.sede, v_nota, now(), v_uid, 'panol_reclasificacion'
    );

    v_total := v_total + v_saldo.cantidad;
  end loop;

  if v_total <= 0.0001 then
    raise exception 'El requisito ya no tiene saldo pendiente de identificar';
  end if;

  perform public.panol_cierre_registrar_evento(
    p_cierre_id,
    'producto_identificado',
    jsonb_build_object(
      'requisito_material_id', v_requisito.id,
      'requisito', v_requisito.descripcion,
      'producto_material_id', v_producto.id,
      'producto', v_producto.descripcion,
      'cantidad', v_total
    )
  );
  perform public.panol_cierre_refrescar_items(p_cierre_id);

  return jsonb_build_object(
    'requisito_material_id', v_requisito.id,
    'producto_material_id', v_producto.id,
    'cantidad', v_total
  );
end;
$function$;
