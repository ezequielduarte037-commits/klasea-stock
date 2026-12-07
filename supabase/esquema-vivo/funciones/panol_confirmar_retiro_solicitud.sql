CREATE OR REPLACE FUNCTION public.panol_confirmar_retiro_solicitud(p_solicitud_id uuid, p_empleado_id uuid DEFAULT NULL::uuid, p_nombre text DEFAULT NULL::text, p_dni text DEFAULT NULL::text, p_metodo text DEFAULT 'manual'::text, p_nfc_uid text DEFAULT NULL::text, p_autorizacion_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_sol record;
  v_item record;
  v_linea record;
  v_material record;
  v_stock numeric;
  v_requerido numeric;
  v_restante numeric;
  v_pendientes int := 0;
  v_faltantes int := 0;
  v_egresos int := 0;
  v_consumibles int := 0;
  v_nota text;
  v_firma jsonb;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if not public.panol_es_operador_solicitudes(v_uid) then
    raise exception 'Sin permiso para confirmar retiros';
  end if;
  if nullif(btrim(coalesce(p_nombre, '')), '') is null then
    raise exception 'Falta identificar a la persona que retira';
  end if;
  if p_metodo not in ('nfc', 'manual') then
    raise exception 'Método de retiro inválido';
  end if;

  select *
    into v_sol
    from public.panol_solicitudes
   where id = p_solicitud_id
   for update;

  if not found then
    raise exception 'Solicitud inexistente';
  end if;
  if v_sol.estado = 'entregado' then
    return jsonb_build_object('ok', true, 'alreadyDelivered', true);
  end if;
  if v_sol.estado <> 'listo' then
    return jsonb_build_object(
      'ok', false, 'code', 'estado',
      'message', 'La solicitud debe estar en Listo para retirar.'
    );
  end if;
  if v_sol.sede_origen is null then
    return jsonb_build_object(
      'ok', false, 'code', 'sede',
      'message', 'Elegí la sede de la que sale el stock.'
    );
  end if;

  -- Sin tarjeta no sale (salvo Pampa, Técnica o admin).
  v_firma := public.retiro_exigir_firma(
    jsonb_build_object('empleado_id', p_empleado_id, 'nfc_uid', p_nfc_uid, 'autorizacion_id', p_autorizacion_id),
    v_sol.sede_origen);

  -- Serializa los movimientos del ledger durante el control y el descuento.
  lock table public.panol_obra_materiales_snapshot in share row exclusive mode;

  select count(*)
    into v_pendientes
    from public.panol_solicitud_items
   where solicitud_id = p_solicitud_id
     and estado = 'pendiente';

  if v_pendientes > 0 then
    return jsonb_build_object(
      'ok', false, 'code', 'pendientes',
      'message', format('Quedan %s ítems pendientes de preparar.', v_pendientes)
    );
  end if;

  -- Se controla por material agrupado: dos renglones del mismo material no
  -- pueden consumir dos veces la misma disponibilidad.
  for v_item in
    select
      i.material_id,
      sum(i.cantidad) as cantidad
    from public.panol_solicitud_items i
    left join public.panol_materiales m on m.id = i.material_id
    where i.solicitud_id = p_solicitud_id
      and i.estado in ('preparado', 'reemplazado')
      and i.material_id is not null
      and not coalesce(i.es_consumible, m.es_consumible, false)
    group by i.material_id
    order by i.material_id
  loop
    v_stock := public.panol_stock_disponible(v_item.material_id, v_sol.sede_origen);
    v_requerido := coalesce(v_item.cantidad, 0);
    if v_requerido > v_stock then
      v_restante := v_stock;
      for v_linea in
        select id, cantidad
          from public.panol_solicitud_items
         where solicitud_id = p_solicitud_id
           and material_id = v_item.material_id
           and estado in ('preparado', 'reemplazado')
         order by orden, created_at, id
      loop
        if coalesce(v_linea.cantidad, 0) <= v_restante then
          v_restante := v_restante - coalesce(v_linea.cantidad, 0);
        else
          update public.panol_solicitud_items
             set estado = 'faltante',
                 faltante_auto = true,
                 stock_disponible_al_marcar = v_restante
           where id = v_linea.id;
          v_restante := 0;
          v_faltantes := v_faltantes + 1;
        end if;
      end loop;
    end if;
  end loop;

  if v_faltantes > 0 then
    return jsonb_build_object(
      'ok', false, 'code', 'faltantes', 'faltantes', v_faltantes,
      'message', 'Cambió el stock: los materiales insuficientes se enviaron a Faltantes de Compras.'
    );
  end if;

  if not exists (
    select 1 from public.panol_solicitud_items
    where solicitud_id = p_solicitud_id
      and estado in ('preparado', 'reemplazado')
  ) then
    return jsonb_build_object(
      'ok', false, 'code', 'sin_items',
      'message', 'No hay ítems preparados para entregar.'
    );
  end if;

  v_nota := format(
    'Retiro por solicitud de pañol N° %s · %s',
    v_sol.numero,
    btrim(p_nombre)
  );

  for v_item in
    select
      i.*,
      coalesce(i.es_consumible, m.es_consumible, false) as consumible_real
    from public.panol_solicitud_items i
    left join public.panol_materiales m on m.id = i.material_id
    where i.solicitud_id = p_solicitud_id
      and i.estado in ('preparado', 'reemplazado')
    order by i.orden, i.created_at
  loop
    select
      null::text as descripcion,
      null::text as codigo,
      null::text as unidad_medida,
      null::text as proveedor,
      null::numeric as precio_unitario,
      null::text as moneda
      into v_material;

    if v_item.material_id is not null then
      select
        m.descripcion, m.codigo, m.unidad_medida, m.proveedor,
        m.precio_unitario, m.moneda
        into v_material
        from public.panol_materiales m
       where m.id = v_item.material_id;
    end if;

    if v_item.consumible_real then
      -- Sin destino de egreso y sin source "egreso": todas las pantallas de
      -- stock lo computan como delta 0, pero el movimiento queda auditable.
      insert into public.panol_obra_materiales_snapshot(
        obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor,
        tipo, tipo_label, precio_unitario, moneda, notas, source, estado,
        recepcion_estado, recepcion_updated_at, stock_sede, stock_nota,
        egreso_at, egreso_por, egreso_nota, retirado_por, sector_destino,
        cantidad_egresada, es_adicional, panol_solicitud_id,
        panol_solicitud_item_id
      )
      values (
        v_sol.obra_id, v_item.material_id,
        coalesce(v_item.descripcion, v_material.descripcion, 'Consumible'),
        coalesce(v_item.codigo, v_material.codigo),
        v_item.cantidad,
        coalesce(v_item.unidad, v_material.unidad_medida, 'unidad'),
        v_material.proveedor,
        'consumible', 'Retiro consumible por solicitud',
        v_material.precio_unitario, v_material.moneda,
        v_nota || ' · [sin impacto stock]',
        'solicitud_consumible_retiro', 'en_panol',
        null, now(), v_sol.sede_origen,
        'Consumible sin stock controlado · cantidad retirada: ' || v_item.cantidad::text,
        now(), v_uid, v_nota, btrim(p_nombre), v_sol.sector,
        0, false, p_solicitud_id, v_item.id
      );
      v_consumibles := v_consumibles + 1;
    else
      insert into public.panol_obra_materiales_snapshot(
        obra_id, obra_origen_id, material_id, descripcion, codigo, cantidad,
        unidad, proveedor, tipo, tipo_label, precio_unitario, moneda, notas,
        source, estado, recepcion_estado, recepcion_updated_at, stock_sede,
        stock_nota, egreso_at, egreso_por, egreso_nota, retirado_por,
        sector_destino, egreso_destino_obra_id, cantidad_egresada,
        es_adicional, panol_solicitud_id, panol_solicitud_item_id
      )
      values (
        null, null, v_item.material_id,
        coalesce(v_item.descripcion, v_material.descripcion, 'Material'),
        coalesce(v_item.codigo, v_material.codigo),
        v_item.cantidad,
        coalesce(v_item.unidad, v_material.unidad_medida, 'unidad'),
        v_material.proveedor,
        'solicitud', 'Egreso por solicitud de pañol',
        v_material.precio_unitario, v_material.moneda,
        v_nota, 'egreso_solicitud', 'egresado', 'egresado', now(),
        v_sol.sede_origen, v_nota, now(), v_uid, v_nota,
        btrim(p_nombre), v_sol.sector, v_sol.obra_id, v_item.cantidad,
        false, p_solicitud_id, v_item.id
      );
      v_egresos := v_egresos + 1;
    end if;
  end loop;

  update public.panol_solicitudes
     set retirado_por_id = p_empleado_id,
         retirado_por_nombre = btrim(p_nombre),
         retirado_por_dni = nullif(btrim(coalesce(p_dni, '')), ''),
         retirado_metodo = p_metodo,
         retiro_autorizacion_id = nullif(v_firma ->> 'autorizacion_id', '')::uuid,
         retirado_nfc_uid = nullif(btrim(coalesce(p_nfc_uid, '')), ''),
         retirado_at = now(),
         estado = 'entregado'
   where id = p_solicitud_id;

  return jsonb_build_object(
    'ok', true,
    'egresos', v_egresos,
    'consumibles', v_consumibles
  );
end;
$function$;
