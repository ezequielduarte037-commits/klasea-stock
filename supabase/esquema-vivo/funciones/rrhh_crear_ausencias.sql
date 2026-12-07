CREATE OR REPLACE FUNCTION public.rrhh_crear_ausencias(p_empleado_ids uuid[], p_desde date, p_hasta date, p_tipo text, p_detalle text DEFAULT NULL::text)
 RETURNS SETOF rrhh_ausencias
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_empleado_id uuid;
  v_tipo text;
  v_detalle text;
  v_existing public.rrhh_ausencias%rowtype;
  v_saved public.rrhh_ausencias%rowtype;
begin
  if not public.rrhh_es_gestor(auth.uid()) then
    raise exception 'Solo RRHH o un administrador pueden registrar ausencias.' using errcode = '42501';
  end if;

  if coalesce(array_length(p_empleado_ids, 1), 0) = 0 then
    raise exception 'Selecciona al menos una persona.' using errcode = '22023';
  end if;
  if p_desde is null or p_hasta is null or p_hasta < p_desde then
    raise exception 'El periodo seleccionado no es valido.' using errcode = '22023';
  end if;

  v_tipo := translate(
    lower(btrim(coalesce(p_tipo, 'otro'))),
    chr(225) || chr(233) || chr(237) || chr(243) || chr(250),
    'aeiou'
  );
  if v_tipo not in ('reposo', 'vacaciones', 'licencia', 'tramite', 'otro') then
    v_tipo := 'otro';
  end if;
  v_detalle := nullif(btrim(coalesce(p_detalle, '')), '');

  foreach v_empleado_id in array p_empleado_ids loop
    if not exists (
      select 1 from public.rrhh_empleados e where e.id = v_empleado_id
    ) then
      raise exception 'Empleado inexistente: %', v_empleado_id using errcode = '23503';
    end if;

    select a.*
      into v_existing
    from public.rrhh_ausencias a
    where a.empleado_id = v_empleado_id
      and a.estado = 'activo'
      and daterange(a.desde, a.hasta, '[]') && daterange(p_desde, p_hasta, '[]')
    order by a.created_at desc
    limit 1;

    if v_existing.id is not null
       and (v_existing.desde <> p_desde or v_existing.hasta <> p_hasta or v_existing.tipo <> v_tipo) then
      raise exception 'La persona ya tiene una ausencia activa superpuesta (% a %).', v_existing.desde, v_existing.hasta
        using errcode = '23P01';
    end if;

    if v_existing.id is not null then
      update public.rrhh_ausencias
      set detalle = v_detalle,
          updated_by = auth.uid(),
          updated_at = now()
      where id = v_existing.id
      returning * into v_saved;
    else
      insert into public.rrhh_ausencias (
        empleado_id, tipo, desde, hasta, detalle, estado, created_by, updated_by
      ) values (
        v_empleado_id, v_tipo, p_desde, p_hasta, v_detalle, 'activo', auth.uid(), auth.uid()
      )
      returning * into v_saved;
    end if;

    return next v_saved;
    v_existing := null;
  end loop;
end;
$function$;
