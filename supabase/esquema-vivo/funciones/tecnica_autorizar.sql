CREATE OR REPLACE FUNCTION public.tecnica_autorizar(p_tecnico_id uuid, p_pin text, p_tipo text, p_empleado_id uuid DEFAULT NULL::uuid, p_sede text DEFAULT NULL::text, p_motivo text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_pin text := btrim(coalesce(p_pin, ''));
  v_hash text;
  v_usuario text;
  v_fallos_actor int;
  v_fallos_tecnico int;
  v_pin_ok boolean := false;
  v_codigo_id uuid;
  v_tiene_codigos boolean;
  v_emp record;
  v_id uuid;
begin
  if v_actor is null then raise exception 'Usuario no autenticado'; end if;
  if not (public.panol_es_operador_solicitudes(v_actor) or public.panol_puede_gestionar_nfc(v_actor)) then
    raise exception 'Sin permiso para pedir autorizaciones.';
  end if;
  if p_tipo not in ('retiro_sin_tarjeta', 'tarjeta') then
    raise exception 'Tipo de autorización inválido.';
  end if;

  select count(*) filter (where actor_id = v_actor),
         count(*) filter (where tecnico_id = p_tecnico_id)
    into v_fallos_actor, v_fallos_tecnico
    from public.tecnica_pin_intentos
   where not ok
     and created_at > now() - interval '15 minutes'
     and (actor_id = v_actor or tecnico_id = p_tecnico_id);
  if v_fallos_actor >= 5 or v_fallos_tecnico >= 8 then
    return jsonb_build_object('ok', false, 'error', 'Demasiados intentos incorrectos. Esperá 15 minutos y probá de nuevo.');
  end if;

  select p.username::text into v_usuario
    from public.profiles p
   where p.id = p_tecnico_id
     and public.es_tecnica_o_admin(p.id)
     and coalesce(p.activo, true);
  if v_usuario is null then
    return jsonb_build_object('ok', false, 'error', 'Esa persona no puede autorizar.');
  end if;

  select t.pin_hash into v_hash from public.tecnica_pines t where t.profile_id = p_tecnico_id;
  select exists (select 1 from public.tecnica_codigos c
                  where c.tecnico_id = p_tecnico_id and c.usado_at is null
                    and c.anulado_at is null and c.vence_at > now())
    into v_tiene_codigos;
  if v_hash is null and not v_tiene_codigos then
    return jsonb_build_object('ok', false, 'error', 'Esa persona no tiene PIN ni códigos sin usar.');
  end if;

  v_pin_ok := v_hash is not null and extensions.crypt(v_pin, v_hash) = v_hash;
  if not v_pin_ok then
    select c.id into v_codigo_id
      from public.tecnica_codigos c
     where c.tecnico_id = p_tecnico_id and c.codigo = v_pin
       and c.usado_at is null and c.anulado_at is null and c.vence_at > now()
     limit 1;
  end if;

  if not v_pin_ok and v_codigo_id is null then
    insert into public.tecnica_pin_intentos (actor_id, tecnico_id, ok) values (v_actor, p_tecnico_id, false);
    if exists (select 1 from public.tecnica_codigos c
                where c.tecnico_id = p_tecnico_id and c.codigo = v_pin
                  and c.creado_at > now() - interval '7 days'
                  and (c.usado_at is not null or c.anulado_at is not null or c.vence_at <= now())) then
      return jsonb_build_object('ok', false,
        'error', 'Ese código ya se usó, venció o lo anularon. Pedí uno nuevo.',
        'restantes', greatest(0, 4 - v_fallos_actor));
    end if;
    return jsonb_build_object('ok', false,
      'error', case when v_hash is null then 'Código incorrecto.' else 'PIN o código incorrecto.' end,
      'restantes', greatest(0, 4 - v_fallos_actor));
  end if;

  if p_tipo = 'retiro_sin_tarjeta' then
    select e.id, e.nombre, coalesce(e.activo, true) activo into v_emp
      from public.rrhh_empleados e where e.id = p_empleado_id;
    if v_emp.id is null then
      return jsonb_build_object('ok', false, 'error', 'Elegí a la persona que retira.');
    end if;
    if not v_emp.activo then
      return jsonb_build_object('ok', false, 'error', v_emp.nombre || ' figura inactivo en RRHH.');
    end if;
  end if;

  -- El código se gasta acá, con la condición repetida: si dos mostradores lo
  -- escriben a la vez, sólo uno lo usa.
  if v_codigo_id is not null then
    update public.tecnica_codigos
       set usado_at = now()
     where id = v_codigo_id and usado_at is null and anulado_at is null and vence_at > now()
    returning id into v_codigo_id;
    if v_codigo_id is null then
      return jsonb_build_object('ok', false, 'error', 'Ese código se acaba de usar. Pedí uno nuevo.');
    end if;
  end if;

  insert into public.tecnica_pin_intentos (actor_id, tecnico_id, ok) values (v_actor, p_tecnico_id, true);
  insert into public.tecnica_autorizaciones (tipo, empleado_id, tecnico_id, actor_id, sede, motivo, codigo_id)
  values (p_tipo, p_empleado_id, p_tecnico_id, v_actor,
          nullif(btrim(coalesce(p_sede, '')), ''), nullif(btrim(coalesce(p_motivo, '')), ''), v_codigo_id)
  returning id into v_id;

  if v_codigo_id is not null then
    update public.tecnica_codigos set autorizacion_id = v_id where id = v_codigo_id;
  end if;

  return jsonb_build_object('ok', true, 'id', v_id, 'tecnico', v_usuario, 'con_codigo', v_codigo_id is not null);
end;
$function$;
