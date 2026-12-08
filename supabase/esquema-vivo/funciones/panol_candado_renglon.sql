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
