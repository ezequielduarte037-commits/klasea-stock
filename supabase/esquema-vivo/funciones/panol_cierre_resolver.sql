CREATE OR REPLACE FUNCTION public.panol_cierre_resolver(p_item_id uuid, p_utilizado numeric DEFAULT 0, p_sobrante_declarado numeric DEFAULT 0, p_recibido numeric DEFAULT 0, p_danado numeric DEFAULT 0, p_aclaracion numeric DEFAULT 0, p_observacion text DEFAULT NULL::text, p_sede text DEFAULT NULL::text, p_idempotency_key text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_item public.panol_obra_cierre_items%rowtype;
  v_cierre public.panol_obra_cierres%rowtype;
  v_obra public.produccion_obras%rowtype;
  v_utilizado numeric := round(greatest(coalesce(p_utilizado, 0), 0)::numeric, 3);
  v_sobrante numeric := round(greatest(coalesce(p_sobrante_declarado, 0), 0)::numeric, 3);
  v_recibido numeric := round(greatest(coalesce(p_recibido, 0), 0)::numeric, 3);
  v_danado numeric := round(greatest(coalesce(p_danado, 0), 0)::numeric, 3);
  v_aclaracion numeric := round(greatest(coalesce(p_aclaracion, 0), 0)::numeric, 3);
  v_total numeric;
  v_obs text := nullif(btrim(coalesce(p_observacion, '')), '');
  v_sede text := nullif(btrim(coalesce(p_sede, '')), '');
  v_key text := nullif(btrim(coalesce(p_idempotency_key, '')), '');
  v_cierre_id uuid;
  v_existente uuid;
  v_prev_utilizado numeric := 0;
  v_prev_sobrante numeric := 0;
  v_prev_recibido numeric := 0;
  v_prev_danado numeric := 0;
  v_prev_aclaracion numeric := 0;
  v_prev_sede text;
  v_prev_obs text;
  v_sede_eff text;
  v_snap uuid;
  v_dev uuid;
  v_nota text;
  v_mismo boolean;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.panol_cierre_puede_operar(v_uid) then
    raise exception 'Sin permiso para revisar materiales de obra';
  end if;

  v_total := v_utilizado + v_sobrante + v_recibido + v_danado + v_aclaracion;
  if v_total <= 0.0001 then
    raise exception 'Indicá al menos una cantidad para resolver';
  end if;

  -- Orden de bloqueo fijo: cabecera → ítem (igual que conciliar/refrescar).
  select cierre_id into v_cierre_id
    from public.panol_obra_cierre_items
   where id = p_item_id;
  if v_cierre_id is null then
    raise exception 'No se encontró el material a revisar';
  end if;

  select * into v_cierre
    from public.panol_obra_cierres
   where id = v_cierre_id
   for update;
  if not found then raise exception 'No se encontró la revisión'; end if;
  if v_cierre.estado = 'conciliada' then
    raise exception 'La revisión ya está conciliada';
  end if;

  select * into v_item
    from public.panol_obra_cierre_items
   where id = p_item_id
   for update;
  if not found then raise exception 'No se encontró el material a revisar'; end if;

  v_sede_eff := coalesce(v_sede, nullif(btrim(coalesce(v_item.sede_sugerida, '')), ''));

  -- Idempotencia: misma clave + mismo contenido → éxito sin repetir.
  -- Misma clave + contenido distinto → rechazo (no silenciar el cambio).
  if v_key is not null then
    perform pg_advisory_xact_lock(hashtextextended(p_item_id::text || '|' || v_key, 0));
    select id into v_existente
      from public.panol_obra_cierre_resoluciones
     where item_id = p_item_id
       and (
         idempotency_key = v_key
         or idempotency_key like v_key || ':%'
       )
     order by created_at
     limit 1;
    if v_existente is not null then
      select
        coalesce(sum(cantidad) filter (where tipo = 'utilizado'), 0),
        coalesce(sum(cantidad) filter (where tipo = 'sobrante_declarado'), 0),
        coalesce(sum(cantidad) filter (where tipo = 'recibido_panol'), 0),
        coalesce(sum(cantidad) filter (where tipo = 'danado'), 0),
        coalesce(sum(cantidad) filter (where tipo = 'pendiente_aclaracion'), 0),
        (array_agg(sede) filter (where tipo = 'recibido_panol' and sede is not null))[1],
        (array_agg(observacion) filter (where observacion is not null))[1]
      into
        v_prev_utilizado, v_prev_sobrante, v_prev_recibido, v_prev_danado, v_prev_aclaracion,
        v_prev_sede, v_prev_obs
      from public.panol_obra_cierre_resoluciones
      where item_id = p_item_id
        and (
          idempotency_key = v_key
          or idempotency_key like v_key || ':%'
        );

      v_mismo :=
        abs(v_prev_utilizado - v_utilizado) <= 0.0001
        and abs(v_prev_sobrante - v_sobrante) <= 0.0001
        and abs(v_prev_recibido - v_recibido) <= 0.0001
        and abs(v_prev_danado - v_danado) <= 0.0001
        and abs(v_prev_aclaracion - v_aclaracion) <= 0.0001
        and (
          v_recibido <= 0.0001
          or coalesce(v_prev_sede, '') = coalesce(v_sede_eff, '')
        )
        and coalesce(v_prev_obs, '') = coalesce(v_obs, '');

      if v_mismo then
        return p_item_id;
      end if;

      raise exception
        'Este reintento ya registró otra operación (utilizado %, sobrante %, recibido %, dañado %, aclaración %). Actualizá la pantalla y cargá de nuevo si hace falta.',
        trim(to_char(v_prev_utilizado, 'FM999999990.999')),
        trim(to_char(v_prev_sobrante, 'FM999999990.999')),
        trim(to_char(v_prev_recibido, 'FM999999990.999')),
        trim(to_char(v_prev_danado, 'FM999999990.999')),
        trim(to_char(v_prev_aclaracion, 'FM999999990.999'));
    end if;
  end if;

  perform public.panol_cierre_refrescar_items(v_cierre.id);
  select * into v_item from public.panol_obra_cierre_items where id = p_item_id for update;
  if not found then raise exception 'No se encontró el material a revisar'; end if;

  if v_item.tipo_origen = 'reservado' then
    if v_utilizado > 0.0001 then
      raise exception 'El material reservado sigue en pañol. Liberarlo a stock o documentar una aclaración; no se puede marcar como instalado sin egreso.';
    end if;
    if v_sobrante > 0.0001 then
      raise exception 'El material reservado ya está en pañol. Liberarlo al stock, no declararlo como sobrante a devolver.';
    end if;
    if v_danado > 0.0001 then
      raise exception 'El material reservado sigue en pañol. Si está dañado, egresalo o registrá la devolución desde el movimiento de salida.';
    end if;
  end if;

  -- Clasificar consume solo lo pendiente de clasificar.
  -- Recibir puede consumir sobrante declarado + lo que aún no se clasificó.
  if (v_utilizado + v_sobrante + v_danado + v_aclaracion)
       > coalesce(v_item.cantidad_pendiente, 0) + 0.0001 then
    raise exception 'La cantidad a clasificar supera lo pendiente (% %)',
      trim(to_char(v_item.cantidad_pendiente, 'FM999999990.999')),
      coalesce(v_item.unidad, '');
  end if;

  if v_recibido > (
       coalesce(v_item.cantidad_sobrante_declarada, 0)
       + coalesce(v_item.cantidad_pendiente, 0)
       - v_utilizado - v_sobrante - v_danado - v_aclaracion
     ) + 0.0001 then
    raise exception 'La cantidad a recibir supera lo pendiente de clasificar más el sobrante por devolver (% %)',
      trim(to_char(
        coalesce(v_item.cantidad_sobrante_declarada, 0) + coalesce(v_item.cantidad_pendiente, 0),
        'FM999999990.999'
      )),
      coalesce(v_item.unidad, '');
  end if;

  if v_recibido > 0.0001 and v_item.material_id is null then
    raise exception 'Este renglón no tiene producto de catálogo. Asigná el producto concreto antes de recibirlo o liberarlo.';
  end if;

  if v_recibido > 0.0001 then
    v_sede := v_sede_eff;
    if v_sede is null then
      raise exception 'Elegí la sede para registrar la recepción';
    end if;
  end if;

  if v_aclaracion > 0.0001 and v_obs is null then
    raise exception 'La aclaración necesita una observación';
  end if;

  if v_aclaracion > 0.0001 and not public.panol_cierre_puede_excepcion(v_uid) then
    -- Pañol puede dejarla pendiente de aclaración; la conciliación con excepción
    -- la cierra un autorizado.
    null;
  end if;

  select * into v_obra from public.produccion_obras where id = v_cierre.obra_id;
  v_nota := concat_ws(' · ',
    format('Cierre %s', coalesce(v_obra.codigo, 'obra')),
    v_obs
  );

  if v_utilizado > 0.0001 then
    insert into public.panol_obra_cierre_resoluciones (
      item_id, cierre_id, tipo, cantidad, observacion, usuario_id, idempotency_key
    ) values (
      p_item_id, v_cierre.id, 'utilizado', v_utilizado, v_obs, v_uid,
      case when v_key is null then null else v_key || ':utilizado' end
    );
  end if;

  if v_sobrante > 0.0001 then
    insert into public.panol_obra_cierre_resoluciones (
      item_id, cierre_id, tipo, cantidad, observacion, usuario_id, idempotency_key
    ) values (
      p_item_id, v_cierre.id, 'sobrante_declarado', v_sobrante, v_obs, v_uid,
      case when v_key is null then null else v_key || ':sobrante' end
    );
  end if;

  if v_recibido > 0.0001 then
    if v_item.tipo_origen = 'reservado' then
      -- Ya está en pañol: liberar la reserva. No crear ingreso ficticio.
      perform public.panol_transferir_producto(
        p_material_id := v_item.material_id,
        p_descripcion := v_item.descripcion,
        p_codigo := v_item.codigo,
        p_cantidad := v_recibido,
        p_unidad := coalesce(v_item.unidad, 'unidad'),
        p_sede := v_sede,
        p_obra_origen_id := v_cierre.obra_id,
        p_obra_destino_id := null,
        p_nota := v_nota,
        p_retirado_por := null,
        p_es_adicional := false
      );
    else
      v_snap := public.panol_ingresar_stock_general(
        p_material_id := v_item.material_id,
        p_descripcion := v_item.descripcion,
        p_codigo := v_item.codigo,
        p_cantidad := v_recibido,
        p_unidad := coalesce(v_item.unidad, 'unidad'),
        p_sede := v_sede,
        p_nota := v_nota,
        p_es_adicional := false
      );
    end if;

    insert into public.panol_obra_cierre_resoluciones (
      item_id, cierre_id, tipo, cantidad, observacion, usuario_id, snapshot_id, sede, idempotency_key
    ) values (
      p_item_id, v_cierre.id, 'recibido_panol', v_recibido, v_obs, v_uid, v_snap, v_sede,
      case when v_key is null then null else v_key || ':recibido' end
    );
  end if;

  if v_danado > 0.0001 then
    if v_item.tipo_origen = 'egresado' and v_item.egreso_snapshot_id is not null then
      v_dev := public.panol_registrar_devolucion(
        p_snapshot_id := v_item.egreso_snapshot_id,
        p_cantidad := v_danado,
        p_motivo := 'roto',
        p_detalle := coalesce(v_obs, 'Cierre de obra: dañado o no reutilizable'),
        p_necesita := 'devuelto',
        p_responsable := 'sin_definir'
      );
    elsif v_item.tipo_origen = 'reservado' then
      raise exception 'El material reservado sigue en pañol. Si está dañado, egresalo o registrá la devolución desde el movimiento de salida.';
    else
      raise exception 'No hay un egreso de origen para abrir la devolución. Registrala desde el kardex de esa salida.';
    end if;

    insert into public.panol_obra_cierre_resoluciones (
      item_id, cierre_id, tipo, cantidad, observacion, usuario_id, devolucion_id, idempotency_key
    ) values (
      p_item_id, v_cierre.id, 'danado', v_danado, v_obs, v_uid, v_dev,
      case when v_key is null then null else v_key || ':danado' end
    );
  end if;

  if v_aclaracion > 0.0001 then
    insert into public.panol_obra_cierre_resoluciones (
      item_id, cierre_id, tipo, cantidad, observacion, excepcion, usuario_id, idempotency_key
    ) values (
      p_item_id, v_cierre.id, 'pendiente_aclaracion', v_aclaracion, v_obs, true, v_uid,
      case when v_key is null then null else v_key || ':aclaracion' end
    );
  end if;

  update public.panol_obra_cierre_items
     set cantidad_utilizada = cantidad_utilizada + v_utilizado,
         -- La recepción solo baja el sobrante YA declarado antes de este llamado.
         -- El sobrante nuevo de esta misma operación queda por devolver.
         cantidad_sobrante_declarada = case
           when tipo_origen = 'egresado' then
             greatest(
               cantidad_sobrante_declarada
                 + v_sobrante
                 - least(v_recibido, cantidad_sobrante_declarada),
               0
             )
           else cantidad_sobrante_declarada + v_sobrante
         end,
         cantidad_recibida = cantidad_recibida + v_recibido,
         cantidad_danada = cantidad_danada + v_danado,
         cantidad_aclaracion = cantidad_aclaracion + v_aclaracion,
         cantidad_reservada = case
           when tipo_origen = 'reservado' then greatest(cantidad_reservada - v_recibido, 0)
           else cantidad_reservada
         end,
         observacion = coalesce(v_obs, observacion)
   where id = p_item_id;

  perform public.panol_cierre_recalcular_item(p_item_id);

  update public.panol_obra_cierres
     set estado = case when estado = 'pendiente' then 'en_revision' else estado end,
         responsable_id = coalesce(responsable_id, v_uid)
   where id = v_cierre.id;

  perform public.panol_cierre_recalcular_cabecera(v_cierre.id);
  perform public.panol_cierre_registrar_evento(
    v_cierre.id,
    'resolucion',
    jsonb_build_object(
      'item_id', p_item_id,
      'utilizado', v_utilizado,
      'sobrante', v_sobrante,
      'recibido', v_recibido,
      'danado', v_danado,
      'aclaracion', v_aclaracion
    )
  );

  return p_item_id;
end;
$function$;
