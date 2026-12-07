CREATE OR REPLACE FUNCTION public.retiro_exigir_firma(p_retiro jsonb, p_sede text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_emp_id uuid := nullif(coalesce(p_retiro, '{}'::jsonb) ->> 'empleado_id', '')::uuid;
  v_uid text := upper(regexp_replace(coalesce(p_retiro ->> 'nfc_uid', ''), '[^0-9A-Za-z]', '', 'g'));
  v_aut_id uuid := nullif(coalesce(p_retiro, '{}'::jsonb) ->> 'autorizacion_id', '')::uuid;
  v_nombre text;
  v_tarjeta text;
  v_activo boolean := false;
  v_aut_ok uuid;
begin
  if v_actor is null then raise exception 'Usuario no autenticado'; end if;

  if v_emp_id is not null then
    select e.nombre, upper(regexp_replace(coalesce(e.nfc_uid, ''), '[^0-9A-Za-z]', '', 'g')), coalesce(e.activo, true)
      into v_nombre, v_tarjeta, v_activo
      from public.rrhh_empleados e where e.id = v_emp_id;
    if not found then v_emp_id := null; v_activo := false; end if;
  end if;

  if v_emp_id is not null and v_activo and length(v_uid) >= 4 and v_tarjeta = v_uid then
    return jsonb_build_object('metodo_firma', 'nfc', 'empleado_id', v_emp_id, 'nombre', v_nombre);
  end if;

  if v_aut_id is not null and v_emp_id is not null then
    update public.tecnica_autorizaciones a
       set usada_at = coalesce(a.usada_at, now())
     where a.id = v_aut_id
       and a.tipo = 'retiro_sin_tarjeta'
       and a.empleado_id = v_emp_id
       and a.actor_id = v_actor
       and a.created_at > now() - interval '2 hours'
    returning a.id into v_aut_ok;
    if v_aut_ok is not null then
      return jsonb_build_object('metodo_firma', 'pin', 'empleado_id', v_emp_id, 'nombre', v_nombre,
        'autorizacion_id', v_aut_ok);
    end if;
  end if;

  -- Laminación Pampa, Técnica/admin y, hasta la fecha de arranque, todos.
  if lower(btrim(coalesce(p_sede, ''))) = 'pampa'
     or public.es_tecnica_o_admin(v_actor)
     or not public.retiro_tarjeta_obligatoria() then
    return jsonb_build_object('metodo_firma', null, 'empleado_id', v_emp_id, 'nombre', v_nombre, 'exento', true);
  end if;

  if length(v_uid) >= 4 then
    raise exception 'La tarjeta apoyada no es la de %. Sin la tarjeta de quien retira no sale material.',
      coalesce(v_nombre, 'quien retira');
  end if;
  if v_aut_id is not null then
    raise exception 'La autorización de Técnica venció o es de otra persona. Pedila de nuevo.';
  end if;
  raise exception 'Sin tarjeta no sale material: apoyá la tarjeta de quien retira o pedí el PIN de Técnica.';
end;
$function$;
