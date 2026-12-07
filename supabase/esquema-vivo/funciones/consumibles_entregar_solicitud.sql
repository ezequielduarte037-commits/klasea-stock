CREATE OR REPLACE FUNCTION public.consumibles_entregar_solicitud(p_solicitud_id uuid, p_empleado_id uuid DEFAULT NULL::uuid, p_nombre text DEFAULT NULL::text, p_dni text DEFAULT NULL::text, p_metodo text DEFAULT 'nfc'::text, p_nfc_uid text DEFAULT NULL::text, p_autorizacion_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sol record;
  v_emp_nombre text;
  v_emp_dni text;
  v_nombre text;
  v_dni text;
  v_n int := 0;
  v_libres int;
  v_materiales int;
  v_firma jsonb;
begin
  if not public.panol_es_operador_solicitudes(auth.uid()) then
    raise exception 'Sin permiso para entregar solicitudes';
  end if;
  if coalesce(p_metodo, '') not in ('nfc', 'manual', 'sin_tarjeta') then
    raise exception 'Método de firma inválido';
  end if;

  select * into v_sol from public.panol_solicitudes where id = p_solicitud_id for update;
  if not found then
    raise exception 'Solicitud inexistente';
  end if;
  -- Reintento después de perder la respuesta: ya está, no se registra de nuevo.
  if v_sol.estado = 'entregado' then
    return jsonb_build_object('ok', true, 'ya_entregada', true, 'numero', v_sol.numero);
  end if;
  if v_sol.estado = 'cancelado' then
    raise exception 'La solicitud N° % está cancelada', v_sol.numero;
  end if;
  if v_sol.sede_origen is null or v_sol.sede_origen not in ('Pampa', 'Chubut') then
    raise exception 'Elegí de qué pañol sale la solicitud (Chubut o Pampa)';
  end if;

  if p_empleado_id is not null then
    select e.nombre, e.dni into v_emp_nombre, v_emp_dni from public.rrhh_empleados e where e.id = p_empleado_id;
  end if;
  v_nombre := coalesce(v_emp_nombre, nullif(btrim(coalesce(p_nombre, '')), ''));
  v_dni := coalesce(v_emp_dni, nullif(btrim(coalesce(p_dni, '')), ''));
  if v_nombre is null then
    raise exception 'Falta quién retira';
  end if;

  -- Nada sale sin registro: un renglón sin producto del catálogo no se puede
  -- descontar, y un material de obra no es un consumible.
  select count(*) filter (where i.material_id is null),
         count(*) filter (where i.material_id is not null and not coalesce(m.es_consumible, false))
    into v_libres, v_materiales
    from public.panol_solicitud_items i
    left join public.panol_materiales m on m.id = i.material_id
   where i.solicitud_id = v_sol.id
     and coalesce(i.cantidad, 0) > 0
     and i.estado in ('pendiente', 'preparado', 'reemplazado');
  if v_libres > 0 then
    raise exception 'Hay % renglón(es) escritos a mano: elegí el producto del catálogo antes de entregar', v_libres;
  end if;
  if v_materiales > 0 then
    raise exception 'La solicitud trae % material(es) que no son consumibles: entregalos desde Solicitudes de materiales', v_materiales;
  end if;

  -- Sin tarjeta no sale (salvo Pampa, Técnica o admin).
  v_firma := public.retiro_exigir_firma(
    jsonb_build_object('empleado_id', p_empleado_id, 'nfc_uid', p_nfc_uid, 'autorizacion_id', p_autorizacion_id),
    v_sol.sede_origen);

  insert into public.consumibles_movimientos (
    material_id, sede, tipo, cantidad,
    empleado_id, empleado_nombre, empleado_dni, metodo_firma,
    obra_id, sector, carril, lote, solicitud_id, origen, nota
  )
  select
    i.material_id, v_sol.sede_origen, 'retiro', -abs(i.cantidad),
    p_empleado_id, v_nombre, v_dni, coalesce(v_firma ->> 'metodo_firma', p_metodo),
    v_sol.obra_id, v_sol.sector, 'planificado', v_sol.id, v_sol.id, 'solicitud',
    'Solicitud N° ' || v_sol.numero
  from public.panol_solicitud_items i
  where i.solicitud_id = v_sol.id
    and i.material_id is not null
    and coalesce(i.cantidad, 0) > 0
    and i.estado in ('pendiente', 'preparado', 'reemplazado')
  -- Mismo orden de candados que el mostrador: no se bloquean entre sí.
  order by i.material_id;
  get diagnostics v_n = row_count;

  if v_n = 0 then
    raise exception 'La solicitud N° % no tiene nada para entregar', v_sol.numero;
  end if;

  update public.panol_solicitud_items
     set estado = 'preparado', updated_at = now()
   where solicitud_id = v_sol.id
     and estado = 'pendiente'
     and coalesce(cantidad, 0) > 0;

  update public.panol_solicitudes
     set estado = 'entregado',
         retirado_por_id = p_empleado_id,
         retirado_por_nombre = v_nombre,
         retirado_por_dni = v_dni,
         retirado_metodo = case when p_metodo = 'nfc' then 'nfc' else 'manual' end,
         retirado_nfc_uid = nullif(btrim(coalesce(p_nfc_uid, '')), ''),
         retiro_autorizacion_id = nullif(v_firma ->> 'autorizacion_id', '')::uuid,
         retirado_at = now(),
         updated_at = now()
   where id = v_sol.id;

  return jsonb_build_object('ok', true, 'movimientos', v_n, 'numero', v_sol.numero, 'retira', v_nombre);
end;
$function$;
