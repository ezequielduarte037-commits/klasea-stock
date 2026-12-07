CREATE OR REPLACE FUNCTION public.panol_anular_retiro_solicitud(p_solicitud_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_sol record;
  v_mov record;
  v_revertidos int := 0;
  v_consumibles int := 0;
  v_marca text := '[anulado] Retiro de solicitud deshecho';
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if not public.panol_es_operador_solicitudes(v_uid) then
    raise exception 'Sin permiso para deshacer retiros';
  end if;

  select *
    into v_sol
    from public.panol_solicitudes
   where id = p_solicitud_id
   for update;

  if not found then
    raise exception 'Solicitud inexistente';
  end if;
  if v_sol.estado <> 'entregado' then
    return jsonb_build_object('ok', true, 'alreadyReverted', true);
  end if;

  lock table public.panol_obra_materiales_snapshot in share row exclusive mode;

  for v_mov in
    select *
      from public.panol_obra_materiales_snapshot
     where panol_solicitud_id = p_solicitud_id
       and source in ('egreso_solicitud', 'solicitud_consumible_retiro')
       and lower(coalesce(notas, '') || ' ' || coalesce(egreso_nota, ''))
           not like '%[anulado]%'
     order by created_at, id
  loop
    if v_mov.source = 'egreso_solicitud' then
      insert into public.panol_obra_materiales_snapshot(
        obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor,
        rubro, tipo, tipo_label, precio_unitario, moneda, notas, source,
        estado, recepcion_estado, recepcion_updated_at, stock_sede, stock_nota,
        egreso_por, cantidad_egresada, es_adicional, panol_solicitud_id,
        panol_solicitud_item_id, reversion_de_id
      )
      values (
        v_mov.obra_id, v_mov.material_id, v_mov.descripcion, v_mov.codigo,
        abs(coalesce(nullif(v_mov.cantidad_egresada, 0), v_mov.cantidad, 0)),
        v_mov.unidad, v_mov.proveedor, v_mov.rubro,
        'reversion', 'Reversión de retiro por solicitud',
        v_mov.precio_unitario, v_mov.moneda,
        'Reversión del movimiento ' || v_mov.id::text,
        'stock_solicitud_reversion', 'en_panol', 'recibido', now(),
        v_mov.stock_sede, 'Stock restituido al deshacer retiro',
        v_uid, 0, coalesce(v_mov.es_adicional, false),
        p_solicitud_id, v_mov.panol_solicitud_item_id, v_mov.id
      );
      v_revertidos := v_revertidos + 1;
    else
      -- El consumible ya tenía delta 0: sólo se anula su registro.
      v_consumibles := v_consumibles + 1;
    end if;

    update public.panol_obra_materiales_snapshot
       set notas = concat_ws(' · ', nullif(notas, ''), v_marca),
           egreso_nota = concat_ws(' · ', nullif(egreso_nota, ''), v_marca),
           stock_nota = concat_ws(' · ', nullif(stock_nota, ''), v_marca)
     where id = v_mov.id;
  end loop;

  update public.panol_solicitudes
     set retirado_por_id = null,
         retirado_por_nombre = null,
         retirado_por_dni = null,
         retirado_metodo = null,
         retirado_nfc_uid = null,
         retirado_at = null,
         estado = 'listo'
   where id = p_solicitud_id;

  return jsonb_build_object(
    'ok', true,
    'revertidos', v_revertidos,
    'consumiblesAnulados', v_consumibles
  );
end;
$function$;
