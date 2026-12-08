-- Revisión por circuito (08/12/2026):
-- 1. panol_egresar_obra_materiales: el retiro de un renglón se controla también
--    contra el saldo de la obra en esa sede (con el mismo bloqueo que el mostrador).
--    El renglón podía decir "3 en pañol" aunque ya hubieran salido por otro
--    movimiento, y se retiraba dos veces.
-- 2. panol_candado_renglon: desde la app no se cambia el producto ni la obra de un
--    renglón en stock o retirado (identificar uno genérico o sin ficha sí).
begin;
CREATE OR REPLACE FUNCTION public.panol_egresar_obra_materiales(p_snapshot_ids uuid[], p_nota text DEFAULT NULL::text, p_retirado_por text DEFAULT NULL::text, p_sector_destino text DEFAULT NULL::text, p_destino_obra_id uuid DEFAULT NULL::uuid, p_cantidades jsonb DEFAULT '{}'::jsonb, p_retiro jsonb DEFAULT NULL::jsonb)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_count int := 0;
  v_row record;
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_retirado text := nullif(btrim(coalesce(p_retirado_por, '')), '');
  v_sector text := nullif(btrim(coalesce(p_sector_destino, '')), '');
  v_raw_qty text;
  v_qty numeric;
  v_available numeric;
  v_firma jsonb;
  v_sede_row text;
  v_saldo numeric;
  v_obra_cod text;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if array_length(p_snapshot_ids, 1) is null then return 0; end if;

  for v_row in
    select s.*, e.sede as envio_sede, m.es_requisito
    from public.panol_obra_materiales_snapshot s
    left join public.panol_envios e on e.id = s.panol_envio_id
    left join public.panol_materiales m on m.id = s.material_id
    where s.id = any(p_snapshot_ids)
    order by s.id
    for update of s
  loop
    if not (
      public.is_panol_manager(v_uid)
      or public.can_receive_envio(coalesce(v_row.envio_sede, v_row.stock_sede), v_uid)
    ) then raise exception 'Sin permiso para egresar uno o más materiales'; end if;
    -- Sin tarjeta no sale (salvo Pampa, Técnica o admin).
    v_firma := public.retiro_exigir_firma(p_retiro, coalesce(v_row.envio_sede, v_row.stock_sede));
    v_retirado := coalesce(v_retirado, v_firma ->> 'nombre');
    if v_row.es_requisito then
      raise exception 'El material % requiere elegir un producto concreto antes de egresarlo', v_row.descripcion;
    end if;
    if public.panol_stock_movimiento_delta(
      v_row.source, v_row.estado, v_row.recepcion_estado,
      v_row.cantidad, v_row.cantidad_egresada
    ) <= 0 then
      raise exception 'El material % no tiene stock disponible en este renglón', v_row.descripcion;
    end if;

    v_available := greatest(coalesce(v_row.cantidad, 0), 0);
    v_raw_qty := p_cantidades ->> v_row.id::text;
    if v_raw_qty is null then
      v_qty := v_available;
    elsif replace(v_raw_qty, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$' then
      v_qty := replace(v_raw_qty, ',', '.')::numeric;
    else
      raise exception 'Cantidad inválida para %', v_row.descripcion;
    end if;
    if v_qty <= 0 or v_qty > v_available + 0.000001 then
      raise exception 'Stock insuficiente para %. Disponible: %, solicitado: %', v_row.descripcion, v_available, v_qty;
    end if;

    -- El renglón puede seguir diciendo que hay aunque la obra ya lo sacó por
    -- otro movimiento (salida por mostrador, liberación, traslado). Manda el
    -- saldo de la obra en esa sede, con el mismo bloqueo que el mostrador.
    if v_row.material_id is not null then
      v_sede_row := coalesce(v_row.stock_sede, v_row.envio_sede);
      perform pg_advisory_xact_lock(hashtextextended(
        concat_ws('|', v_row.material_id::text, lower(coalesce(v_sede_row, '')), coalesce(v_row.obra_id::text, 'stock')), 0
      ));
      v_saldo := public.panol_stock_disponible_ubicacion(v_row.material_id, v_sede_row, v_row.obra_id);
      if v_qty > v_saldo + 0.000001 then
        select codigo into v_obra_cod from public.produccion_obras where id = v_row.obra_id;
        raise exception 'Stock insuficiente para "%": el renglón dice %, pero % tiene % en %. Lo demás ya salió por otro movimiento.',
          v_row.descripcion, v_available, coalesce('la obra ' || v_obra_cod, 'el stock libre'), v_saldo, coalesce(v_sede_row, 'la sede')
          using errcode = 'P0001', hint = 'saldo_obra';
      end if;
    end if;

    if v_qty >= v_available - 0.000001 then
      update public.panol_obra_materiales_snapshot
         set estado = 'egresado',
             obra_origen_id = coalesce(obra_origen_id, obra_id),
             obra_id = coalesce(p_destino_obra_id, obra_id),
             egreso_destino_obra_id = p_destino_obra_id,
             egreso_at = now(), egreso_por = v_uid, egreso_nota = v_nota,
             retirado_por = v_retirado, sector_destino = v_sector,
             retirado_empleado_id = nullif(v_firma ->> 'empleado_id', '')::uuid,
             retiro_metodo = v_firma ->> 'metodo_firma',
             retiro_autorizacion_id = nullif(v_firma ->> 'autorizacion_id', '')::uuid,
             cantidad_egresada = coalesce(cantidad_egresada, 0) + v_available,
             updated_at = now()
       where id = v_row.id;
    else
      update public.panol_obra_materiales_snapshot
         set cantidad = v_available - v_qty,
             cantidad_egresada = coalesce(cantidad_egresada, 0) + v_qty,
             updated_at = now()
       where id = v_row.id;

      -- Es una fila de historial: el descuento ya ocurrió al reducir la fila
      -- original. Por eso su source deliberadamente no comienza con `egreso`.
      insert into public.panol_obra_materiales_snapshot(
        obra_id, obra_origen_id, material_id, requisito_material_id,
        descripcion, codigo, cantidad, unidad, proveedor, rubro,
        tipo, tipo_label, precio_unitario, moneda, notas, source, orden,
        estado, purchase_request_id, purchase_request_item_id,
        panol_envio_id, panol_envio_item_id, recepcion_estado,
        recepcion_cantidad_recibida, recepcion_nota, recepcion_updated_at,
        egreso_at, egreso_por, egreso_nota, retirado_por, sector_destino,
        retirado_empleado_id, retiro_metodo, retiro_autorizacion_id,
        egreso_destino_obra_id, cantidad_egresada, stock_sede, stock_nota,
        es_adicional, producto_asignado_at, producto_asignado_por,
        producto_asignacion_origen
      ) values (
        coalesce(p_destino_obra_id, v_row.obra_id),
        coalesce(v_row.obra_origen_id, v_row.obra_id),
        v_row.material_id, coalesce(v_row.requisito_material_id, v_row.material_id),
        v_row.descripcion, v_row.codigo, v_qty, v_row.unidad, v_row.proveedor, v_row.rubro,
        v_row.tipo, v_row.tipo_label, v_row.precio_unitario, v_row.moneda,
        v_row.notas, 'historial_retiro_parcial', v_row.orden, 'egresado',
        v_row.purchase_request_id, v_row.purchase_request_item_id,
        v_row.panol_envio_id, v_row.panol_envio_item_id, 'egresado',
        v_qty::text, v_row.recepcion_nota, now(), now(), v_uid, v_nota,
        v_retirado, v_sector, nullif(v_firma ->> 'empleado_id', '')::uuid, v_firma ->> 'metodo_firma', nullif(v_firma ->> 'autorizacion_id', '')::uuid, p_destino_obra_id, v_qty,
        v_row.stock_sede, v_row.stock_nota, coalesce(v_row.es_adicional, false),
        v_row.producto_asignado_at, v_row.producto_asignado_por,
        v_row.producto_asignacion_origen
      );
    end if;

    v_count := v_count + 1;
    if v_row.panol_envio_id is not null then
      insert into public.panol_envio_eventos(
        envio_id, item_id, tipo, estado_anterior, estado_nuevo, nota, actor_id
      ) values (
        v_row.panol_envio_id, v_row.panol_envio_item_id, 'egreso_material',
        v_row.estado, 'egresado',
        concat_ws(' - ', v_nota, case when p_destino_obra_id is not null then 'Reasignado' end),
        v_uid
      );
    end if;
  end loop;

  return v_count;
end;
$function$;


CREATE OR REPLACE FUNCTION public.panol_candado_renglon()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_desde_app boolean := current_user in ('authenticated', 'anon');
  v_origen text := coalesce(nullif(current_setting('app.audit_origin', true), ''), '');
  v_estados_stock constant text[] := array['en_panol', 'recibido', 'parcial', 'egresado'];
begin
  if current_setting('app.panol_candado', true) = 'off' then
    return coalesce(new, old);
  end if;

  if not public.panol_renglon_protegido(old.estado, old.recepcion_estado, old.source, old.cantidad_egresada) then
    return coalesce(new, old);
  end if;

  if tg_op = 'DELETE' then
    raise exception 'No se puede borrar "%": ya está en el pañol o fue retirado. Corregilo desde el pañol para que quede el historial.',
      coalesce(old.descripcion, old.id::text)
      using errcode = 'P0001', hint = 'candado_stock_panol';
  end if;

  -- La regularización del pañol (panol_cambiar_estado_snapshot) es el camino
  -- para corregir a mano; pide permisos de pañol y queda auditada.
  if v_origen like 'regularizacion%' then
    return new;
  end if;

  -- a) Volver atrás: de stock/retirado a pendiente, pedido, comprado, etc.
  if lower(coalesce(new.estado, '')) <> all (v_estados_stock) then
    if v_desde_app then
      raise exception '"%" ya está en el pañol o fue retirado: no puede volver a "%". Si hay que corregirlo, lo hace el pañol.',
        coalesce(old.descripcion, old.id::text), coalesce(new.estado, 'sin estado')
        using errcode = 'P0001', hint = 'candado_stock_panol';
    end if;
    -- Una sincronización de la base (Compras, avisos) no pisa el estado.
    new.estado := old.estado;
    new.recepcion_estado := old.recepcion_estado;
    new.recepcion_cantidad_recibida := old.recepcion_cantidad_recibida;
  end if;

  -- b) Cantidad de algo que ya es stock o ya salió.
  if new.cantidad is distinct from old.cantidad
     or new.cantidad_egresada is distinct from old.cantidad_egresada then
    if v_desde_app then
      raise exception 'No se puede cambiar la cantidad de "%": ya está en el pañol o fue retirado. Si hay que corregirla, lo hace el pañol.',
        coalesce(old.descripcion, old.id::text)
        using errcode = 'P0001', hint = 'candado_stock_panol';
    end if;
    if v_origen = 'matriz_linea' then
      new.cantidad := old.cantidad;
      new.cantidad_egresada := old.cantidad_egresada;
    end if;
  end if;

  -- c) Producto u obra de algo que ya es stock o ya salió, desde la app.
  -- Identificar un renglón genérico o sin ficha sí se puede; cambiar un
  -- producto por otro movería stock sin movimiento físico.
  if v_desde_app then
    if new.obra_id is distinct from old.obra_id then
      raise exception 'No se puede cambiar la obra de "%": ya está en el pañol o fue retirado. Para pasarlo a otra obra, se reasigna desde el pañol.',
        coalesce(old.descripcion, old.id::text)
        using errcode = 'P0001', hint = 'candado_stock_panol';
    end if;
    if old.material_id is not null
       and new.material_id is distinct from old.material_id
       and not coalesce((select m.es_requisito from public.panol_materiales m where m.id = old.material_id), false) then
      raise exception 'No se puede cambiar el producto de "%": ya está en el pañol o fue retirado. Si es el mismo producto con otra ficha, se fusionan las fichas; si es otro, se reclasifica en el pañol.',
        coalesce(old.descripcion, old.id::text)
        using errcode = 'P0001', hint = 'candado_stock_panol';
    end if;
  end if;

  return new;
end;
$function$;

commit;
