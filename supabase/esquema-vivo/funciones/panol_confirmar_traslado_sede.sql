CREATE OR REPLACE FUNCTION public.panol_confirmar_traslado_sede(p_traslado_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_traslado public.panol_traslados_sede%rowtype;
  v_material public.panol_materiales%rowtype;
  v_ingreso_id uuid;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  select * into v_traslado
    from public.panol_traslados_sede
   where id = p_traslado_id for update;
  if not found then raise exception 'Traslado inexistente'; end if;
  if v_traslado.estado <> 'en_transito' then
    raise exception 'Este traslado ya fue confirmado o cancelado';
  end if;
  if not public.can_receive_envio(v_traslado.sede_destino, v_uid) then
    raise exception 'Tu cuenta no puede recibir en %', v_traslado.sede_destino;
  end if;

  select * into v_material from public.panol_materiales
   where id = v_traslado.material_id;
  insert into public.panol_obra_materiales_snapshot (
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, unidad, proveedor,
    tipo, tipo_label, notas, source, estado, recepcion_estado,
    recepcion_updated_at, stock_sede, stock_nota,
    panol_traslado_sede_id
  ) values (
    v_traslado.obra_id, v_traslado.obra_id,
    v_traslado.material_id, v_traslado.requisito_material_id,
    v_material.descripcion, v_material.codigo, v_traslado.cantidad,
    coalesce(v_material.unidad_medida, 'unidad'), v_material.proveedor,
    'traslado_sede', 'Traslado desde ' || v_traslado.sede_origen,
    v_traslado.nota, 'transferencia_ingreso_sede', 'en_panol', 'recibido',
    now(), v_traslado.sede_destino,
    v_traslado.sede_origen || ' → ' || v_traslado.sede_destino,
    v_traslado.id
  ) returning id into v_ingreso_id;

  update public.panol_traslados_sede
     set estado = 'recibido', ingreso_snapshot_id = v_ingreso_id,
         recibido_por = v_uid, recibido_at = now()
   where id = v_traslado.id;
  return v_ingreso_id;
end;
$function$;
