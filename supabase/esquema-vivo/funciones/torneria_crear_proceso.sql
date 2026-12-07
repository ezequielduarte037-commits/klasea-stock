CREATE OR REPLACE FUNCTION public.torneria_crear_proceso(p_obra_id uuid, p_plantilla_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_linea_id uuid;
  v_linea_nombre text;
  v_plantilla uuid;
  v_proceso uuid;
begin
  if not public.is_torneria_editor(v_uid) then
    raise exception 'Sin permiso para crear seguimientos de torneria';
  end if;

  select linea_id, linea_nombre
    into v_linea_id, v_linea_nombre
    from public.produccion_obras
   where id = p_obra_id;
  if not found then raise exception 'Obra inexistente'; end if;

  select coalesce(
    p_plantilla_id,
    (select id from public.torneria_plantillas where linea_id = v_linea_id and activa limit 1)
  ) into v_plantilla;
  if v_plantilla is null then
    raise exception 'La linea % no tiene plantilla de torneria', coalesce(v_linea_nombre, 'sin asignar');
  end if;

  insert into public.torneria_procesos(
    obra_id, plantilla_id, nombre, estado, created_by, updated_by
  )
  values (
    p_obra_id,
    v_plantilla,
    'Mecanica / Torneria - ' || coalesce(
      (select codigo from public.produccion_obras where id = p_obra_id),
      'Obra'
    ),
    'activo',
    v_uid,
    v_uid
  )
  returning id into v_proceso;

  insert into public.torneria_items(
    proceso_id, plantilla_item_id, clave, grupo, descripcion, cantidad, unidad,
    proveedor_compra, material_id, solicitado_por_torneria, compra_estado,
    requiere_confirmacion, alerta, notas, orden, created_by, updated_by
  )
  select
    v_proceso, pi.id, pi.clave, pi.grupo, pi.descripcion, pi.cantidad, pi.unidad,
    pi.proveedor_compra, pi.material_id, pi.solicitado_por_torneria,
    'pendiente_solicitud', pi.requiere_confirmacion, pi.alerta, pi.notas, pi.orden,
    v_uid, v_uid
  from public.torneria_plantilla_items pi
  where pi.plantilla_id = v_plantilla and pi.activa
  order by pi.orden;

  insert into public.torneria_operaciones(
    proceso_id, plantilla_operacion_id, clave, grupo, nombre, tipo, viaje,
    destino, descripcion, depende_de, orden, created_by, updated_by
  )
  select
    v_proceso, po.id, po.clave, po.grupo, po.nombre, po.tipo, po.viaje,
    case
      when po.tipo = 'torneria' then 'Torneria'
      when po.tipo = 'plegadora' then 'Plegadora'
      else po.destino_sugerido
    end,
    po.descripcion, po.depende_de, po.orden, v_uid, v_uid
  from public.torneria_plantilla_operaciones po
  where po.plantilla_id = v_plantilla and po.activa
  order by po.orden;

  insert into public.torneria_operacion_items(
    operacion_id, item_id, cantidad_requerida
  )
  select
    op.id, it.id, poi.cantidad
  from public.torneria_plantilla_operacion_items poi
  join public.torneria_plantilla_operaciones pop on pop.id = poi.operacion_id
  join public.torneria_plantilla_items pit on pit.id = poi.item_id
  join public.torneria_operaciones op
    on op.proceso_id = v_proceso and op.clave = pop.clave
  join public.torneria_items it
    on it.proceso_id = v_proceso and it.clave = pit.clave
  where pop.plantilla_id = v_plantilla;

  insert into public.torneria_historial(
    proceso_id, entidad, entidad_id, accion, detalle, actor_id
  )
  values (
    v_proceso, 'proceso', v_proceso, 'creado',
    jsonb_build_object('obra_id', p_obra_id, 'plantilla_id', v_plantilla),
    v_uid
  );

  return v_proceso;
exception
  when unique_violation then
    raise exception 'La obra ya tiene un seguimiento de torneria';
end;
$function$;
