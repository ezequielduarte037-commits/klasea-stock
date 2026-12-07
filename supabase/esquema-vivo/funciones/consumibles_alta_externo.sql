CREATE OR REPLACE FUNCTION public.consumibles_alta_externo(p_id uuid, p_nombre text, p_empresa text, p_dni text DEFAULT NULL::text, p_sede text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_nombre text := regexp_replace(trim(coalesce(p_nombre, '')), '\s+', ' ', 'g');
  v_empresa text := regexp_replace(trim(coalesce(p_empresa, '')), '\s+', ' ', 'g');
  v_dni text := nullif(regexp_replace(coalesce(p_dni, ''), '\D', '', 'g'), '');
  v_contratista public.rrhh_contratistas;
  v_emp public.rrhh_empleados;
  v_quien text;
begin
  if not public.panol_es_operador_solicitudes(auth.uid()) then
    raise exception 'Sin permiso para dar de alta externos';
  end if;
  if length(v_nombre) < 3 then
    raise exception 'Escribí el apellido y el nombre';
  end if;
  if length(v_empresa) < 2 then
    raise exception 'Escribí la empresa (o el nombre del que lo manda)';
  end if;
  if v_dni is not null and length(v_dni) not between 7 and 8 then
    raise exception 'El DNI tiene que tener 7 u 8 números';
  end if;

  -- Reintento del mismo alta: devuelve lo ya creado.
  select * into v_emp from public.rrhh_empleados where id = p_id;
  if not found and v_dni is not null then
    -- Ya está en RRHH con ese DNI (externo o no): se usa esa persona.
    select * into v_emp from public.rrhh_empleados where dni = v_dni;
  end if;

  if v_emp.id is null then
    perform pg_advisory_xact_lock(hashtext('consumibles:externo:' || lower(v_empresa)));
    select * into v_contratista
      from public.rrhh_contratistas
     where lower(trim(nombre)) = lower(v_empresa)
     order by externo desc, created_at
     limit 1;
    if v_contratista.id is null then
      insert into public.rrhh_contratistas (nombre, activo, externo)
      values (v_empresa, true, true)
      returning * into v_contratista;
    end if;

    -- La misma persona de la misma empresa ya cargada sin DNI: no se duplica.
    select * into v_emp
      from public.rrhh_empleados
     where contratista_id = v_contratista.id
       and lower(regexp_replace(trim(nombre), '\s+', ' ', 'g')) = lower(v_nombre)
     limit 1;

    if v_emp.id is null then
      select nullif(trim(username), '') into v_quien from public.profiles where id = auth.uid();
      insert into public.rrhh_empleados (id, nombre, dni, grupo, contratista_id, ficha, activo, sede, notas, provisorio, alta_origen, externo)
      values (
        coalesce(p_id, gen_random_uuid()), v_nombre, v_dni, 'contratista', v_contratista.id, false, true,
        nullif(trim(coalesce(p_sede, '')), ''),
        'Externo: alta desde el mostrador de consumibles el '
          || to_char(now() at time zone 'America/Argentina/Buenos_Aires', 'DD/MM/YYYY')
          || coalesce(' por ' || v_quien, '') || '. Completar en RRHH.', true, 'panol', true
      )
      returning * into v_emp;
    end if;
  end if;

  select * into v_contratista from public.rrhh_contratistas where id = v_emp.contratista_id;

  return jsonb_build_object(
    'id', v_emp.id,
    'nombre', v_emp.nombre,
    'dni', v_emp.dni,
    'sede', v_emp.sede,
    'activo', v_emp.activo,
    'foto_url', v_emp.foto_url,
    'nfc_uid', v_emp.nfc_uid,
    'empresa', case when v_emp.grupo = 'contratista' then v_contratista.nombre end,
    'externo', coalesce(v_emp.externo, false),
    'nuevo', v_emp.id = p_id, 'provisorio', v_emp.provisorio
  );
end;
$function$;
