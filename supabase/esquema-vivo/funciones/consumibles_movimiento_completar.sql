CREATE OR REPLACE FUNCTION public.consumibles_movimiento_completar()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_emp record;
  v_empresa text;
  v_externo boolean;
  v_costo numeric;
  v_cupo numeric;
  v_hoy numeric;
  v_dia_desde timestamptz;
  v_desde_app boolean := current_user in ('authenticated', 'anon');
begin
  perform pg_advisory_xact_lock(hashtext('consumibles:' || new.material_id::text || ':' || new.sede));

  if v_desde_app then
    -- La cola sin conexión del mostrador manda la hora real del retiro. Se
    -- acepta hasta 72 h atrás; más vieja, se registra ahora y se anota.
    if new.created_at is null or new.created_at > now() + interval '5 minutes' then
      new.created_at := now();
    elsif new.created_at < now() - interval '72 hours' then
      new.nota := concat_ws(' · ', nullif(new.nota, ''),
        'Hora real ' || to_char(new.created_at at time zone 'America/Argentina/Buenos_Aires', 'DD/MM HH24:MI') || ', registrado tarde');
      new.created_at := now();
    end if;
    new.created_by := auth.uid();
  else
    new.created_at := coalesce(new.created_at, now());
    new.created_by := coalesce(new.created_by, auth.uid());
  end if;

  -- El costo de un retiro o una devolución es el vigente; el de un ingreso
  -- puede venir de la factura.
  select c.costo_unitario_ars, c.cupo_diario into v_costo, v_cupo
    from public.consumibles_config c
   where c.material_id = new.material_id;
  if new.tipo <> 'ingreso' and v_desde_app then
    new.costo_unitario_ars := v_costo;
  else
    new.costo_unitario_ars := coalesce(new.costo_unitario_ars, v_costo);
  end if;

  -- Nombre, DNI y empresa (si es contratista) salen siempre de RRHH cuando hay empleado.
  if new.empleado_id is not null then
    select d.nombre, d.dni into v_emp from public.consumibles_datos_empleado(new.empleado_id) d;
    if v_emp.nombre is not null then
      new.empleado_nombre := v_emp.nombre;
      new.empleado_dni := v_emp.dni;
    end if;
    select x.empresa, x.externo into v_empresa, v_externo from public.consumibles_empresa_empleado(new.empleado_id) x;
    new.empleado_empresa := v_empresa;
    new.empleado_externo := coalesce(v_externo, false);
  end if;

  -- Cupo diario por persona y producto, en el día de Argentina del retiro.
  -- Con el candado de arriba, el saldo que se lee es el que vale.
  if new.tipo = 'retiro' and new.empleado_id is not null and v_cupo is not null and not new.fuera_cupo then
    v_dia_desde := date_trunc('day', new.created_at at time zone 'America/Argentina/Buenos_Aires')
                   at time zone 'America/Argentina/Buenos_Aires';
    select coalesce(sum(-m.cantidad), 0) into v_hoy
      from public.consumibles_movimientos m
     where m.empleado_id = new.empleado_id
       and m.material_id = new.material_id
       and m.tipo = 'retiro'
       and m.anulado_at is null
       and m.created_at >= v_dia_desde
       and m.created_at < v_dia_desde + interval '1 day';
    if v_hoy + abs(new.cantidad) > v_cupo then
      new.fuera_cupo := true;
    end if;
  end if;

  return new;
end;
$function$;
