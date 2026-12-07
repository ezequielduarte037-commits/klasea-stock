CREATE OR REPLACE FUNCTION public.panol_registrar_devolucion(p_snapshot_id uuid, p_cantidad numeric, p_motivo text DEFAULT 'defectuoso'::text, p_detalle text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_snap public.panol_obra_materiales_snapshot%rowtype;
  v_obra_codigo text;
  v_aviso uuid;
  v_devolucion uuid;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if coalesce(p_cantidad, 0) <= 0 then
    raise exception 'La cantidad devuelta tiene que ser mayor a cero';
  end if;

  select * into v_snap
    from public.panol_obra_materiales_snapshot
   where id = p_snapshot_id;
  if not found then
    raise exception 'No se encontro el egreso de origen';
  end if;

  select codigo into v_obra_codigo
    from public.produccion_obras where id = v_snap.obra_id;

  -- La necesidad de la obra vuelve a abrirse por lo devuelto.
  update public.panol_obra_materiales_snapshot
     set cantidad_en_reclamo = coalesce(cantidad_en_reclamo, 0) + p_cantidad,
         updated_at = now()
   where id = p_snapshot_id;

  -- Compras decide que se hace. Por eso el aviso se crea siempre, no solo
  -- cuando alguien se acuerda de avisar.
  insert into public.compras_avisos (
    titulo, detalle, material, project_id, destino, prioridad, origen, source_ref, created_by
  ) values (
    format('Devolución: %s', v_snap.descripcion),
    format(
      '%s unidades volvieron del pañol como %s.%s Definir si se manda a reparar o se reclama la reposición.',
      trim(to_char(p_cantidad, 'FM999999990.999')),
      coalesce(p_motivo, 'defectuoso'),
      case when p_detalle is null or btrim(p_detalle) = '' then '' else ' ' || p_detalle || '.' end
    ),
    v_snap.descripcion,
    v_snap.obra_id,
    case when v_obra_codigo is null then null else 'Obra ' || v_obra_codigo end,
    'alta',
    'panol_devolucion',
    p_snapshot_id::text,
    v_uid
  )
  returning id into v_aviso;

  insert into public.panol_devoluciones (
    material_id, descripcion, cantidad, unidad,
    snapshot_id, obra_id, retirado_por,
    motivo, detalle, estado, registrado_por, aviso_id
  ) values (
    v_snap.material_id, v_snap.descripcion, p_cantidad, v_snap.unidad,
    p_snapshot_id, v_snap.obra_id, v_snap.retirado_por,
    coalesce(p_motivo, 'defectuoso'), p_detalle, 'devuelto', v_uid, v_aviso
  )
  returning id into v_devolucion;

  return v_devolucion;
end;
$function$;

CREATE OR REPLACE FUNCTION public.panol_registrar_devolucion(p_snapshot_id uuid, p_cantidad numeric, p_motivo text DEFAULT 'defectuoso'::text, p_detalle text DEFAULT NULL::text, p_necesita text DEFAULT 'devuelto'::text, p_responsable text DEFAULT 'sin_definir'::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_snap public.panol_obra_materiales_snapshot%rowtype;
  v_obra_codigo text;
  v_aviso uuid;
  v_devolucion uuid;
  v_estado text;
  v_responsable text;
  v_que_hacer text;
  v_de_quien text;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if coalesce(p_cantidad, 0) <= 0 then
    raise exception 'La cantidad devuelta tiene que ser mayor a cero';
  end if;

  v_responsable := case p_responsable
    when 'proveedor' then 'proveedor'
    when 'nosotros' then 'nosotros'
    else 'sin_definir'
  end;

  v_estado := case p_necesita
    when 'en_reparacion' then 'en_reparacion'
    when 'esperando_reposicion' then 'esperando_reposicion'
    else 'devuelto'
  end;

  -- Si lo rompimos nosotros no hay nada que reclamarle a nadie: el aviso a
  -- Compras tiene que decir eso, si no salen a pelear una garantia que no
  -- existe y queman la relacion con el proveedor al pedo.
  v_de_quien := case v_responsable
    when 'nosotros' then ' Se rompio en obra: no es reclamable al proveedor.'
    when 'proveedor' then ' Vino fallado de fabrica.'
    else ''
  end;

  v_que_hacer := case
    when v_responsable = 'nosotros' and v_estado = 'esperando_reposicion'
      then 'Hay que comprar el reemplazo.'
    when v_estado = 'en_reparacion' then 'Hay que mandarlo a reparar.'
    when v_estado = 'esperando_reposicion' then 'Hay que reclamar la reposicion al proveedor.'
    else 'Definir si se manda a reparar o se repone.'
  end;

  select * into v_snap
    from public.panol_obra_materiales_snapshot
   where id = p_snapshot_id;
  if not found then
    raise exception 'No se encontro el egreso de origen';
  end if;

  select codigo into v_obra_codigo
    from public.produccion_obras where id = v_snap.obra_id;

  update public.panol_obra_materiales_snapshot
     set cantidad_en_reclamo = coalesce(cantidad_en_reclamo, 0) + p_cantidad,
         updated_at = now()
   where id = p_snapshot_id;

  insert into public.compras_avisos (
    titulo, detalle, material, project_id, destino, prioridad, origen, source_ref, created_by
  ) values (
    format('Devolución: %s', v_snap.descripcion),
    format(
      '%s unidades volvieron del pañol como %s.%s%s %s',
      trim(to_char(p_cantidad, 'FM999999990.999')),
      coalesce(p_motivo, 'defectuoso'),
      case when p_detalle is null or btrim(p_detalle) = '' then '' else ' ' || p_detalle || '.' end,
      v_de_quien,
      v_que_hacer
    ),
    v_snap.descripcion,
    v_snap.obra_id,
    case when v_obra_codigo is null then null else 'Obra ' || v_obra_codigo end,
    'alta',
    'panol_devolucion',
    p_snapshot_id::text,
    v_uid
  )
  returning id into v_aviso;

  insert into public.panol_devoluciones (
    material_id, descripcion, cantidad, unidad,
    snapshot_id, obra_id, retirado_por,
    motivo, detalle, estado, responsable, registrado_por, aviso_id, salida_at
  ) values (
    v_snap.material_id, v_snap.descripcion, p_cantidad, v_snap.unidad,
    p_snapshot_id, v_snap.obra_id, v_snap.retirado_por,
    coalesce(p_motivo, 'defectuoso'), p_detalle, v_estado, v_responsable, v_uid, v_aviso,
    case when v_estado <> 'devuelto' then now() end
  )
  returning id into v_devolucion;

  return v_devolucion;
end;
$function$;
