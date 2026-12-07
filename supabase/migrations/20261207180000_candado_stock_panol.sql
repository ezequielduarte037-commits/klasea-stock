-- Candado del stock del pañol + arreglos de recepción (07/12/2026).
--
-- Relevamiento del 07/12: el stock se rompía porque otros circuitos (matriz,
-- Compras, avisos, la lista de obra) escribían sobre renglones que ya estaban
-- en el pañol o ya se habían retirado. Esta migración:
--
--   1. Candado: un renglón que cuenta como stock o que ya se retiró no puede
--      volver a pendiente/pedido/comprado, ni cambiar su cantidad desde la app,
--      ni borrarse. Sólo el pañol (sus funciones) o la regularización lo cambian.
--   2. Recibir un aviso por menos de lo que pide el renglón divide el renglón:
--      lo recibido entra al stock y el resto queda pendiente. Antes entraba el
--      renglón entero (TV 43": aviso de 1 sobre renglón de 2 → 2 en stock).
--   3. Lo que Compras compra para stock (sin obra) entra al stock al recibirlo.
--      Antes el aviso quedaba "recibido" y no se creaba ningún renglón.
--
-- Escape para correcciones a mano (scripts de regularización):
--   select set_config('app.panol_candado', 'off', true);

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Candado
-- ─────────────────────────────────────────────────────────────────────────────

-- Misma regla que rowCountsAsStock / rowHasRecordedEgreso de
-- src/features/panol/panolMovimientos.js.
create or replace function public.panol_renglon_protegido(
  p_estado text,
  p_recepcion_estado text,
  p_source text,
  p_cantidad_egresada numeric
) returns boolean
language sql
immutable
as $$
  select
    coalesce(p_cantidad_egresada, 0) > 0
    or lower(coalesce(p_estado, '')) = 'egresado'
    or (
      lower(coalesce(p_estado, '')) in ('en_panol', 'recibido', 'parcial')
      and lower(coalesce(p_source, '')) <> 'ajuste_ubicacion'
      and (
        lower(coalesce(p_recepcion_estado, '')) in ('recibido', 'parcial')
        or lower(coalesce(p_source, '')) in ('stock_general', 'remito', 'transferencia_ingreso', 'ajuste_ingreso', 'reclasificacion_ingreso')
        or lower(coalesce(p_source, '')) like 'stock\_%'
        or lower(coalesce(p_source, '')) like 'transferencia\_ingreso%'
      )
    );
$$;

-- No es SECURITY DEFINER a propósito: current_user dice quién escribe.
--   authenticated / anon → la app escribiendo directo (o una función invoker).
--   cualquier otro rol    → una función de la base (las del pañol son definer).
create or replace function public.panol_candado_renglon()
returns trigger
language plpgsql
set search_path to 'public'
as $$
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

  return new;
end;
$$;

-- "aa_" para correr antes que los demás BEFORE (van por orden alfabético) y
-- que ningún otro trigger trabaje sobre un cambio que después se rechaza.
drop trigger if exists trg_aa_panol_candado_renglon on public.panol_obra_materiales_snapshot;
create trigger trg_aa_panol_candado_renglon
  before update or delete on public.panol_obra_materiales_snapshot
  for each row execute function public.panol_candado_renglon();

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Recibir un aviso por menos de lo que pide el renglón
-- ─────────────────────────────────────────────────────────────────────────────

create or replace function public.panol_numero_o_null(p_texto text)
returns numeric
language sql
immutable
as $$
  select case
    when replace(btrim(coalesce(p_texto, '')), ',', '.') ~ '^[0-9]+([.][0-9]+)?$'
      then replace(btrim(p_texto), ',', '.')::numeric
    else null
  end;
$$;

create or replace function public.sync_obra_snapshot_from_panol_item()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_snapshot_id uuid;
  v_envio_id uuid;
  v_estado_snapshot text;
  v_s public.panol_obra_materiales_snapshot%rowtype;
  v_resto_id uuid;
  v_recibido numeric;
begin
  v_snapshot_id := new.obra_snapshot_item_id;

  if v_snapshot_id is null and new.purchase_request_item_id is not null then
    select s.id
      into v_snapshot_id
      from public.panol_obra_materiales_snapshot s
     where s.purchase_request_item_id = new.purchase_request_item_id
     order by s.created_at desc
     limit 1;

    if v_snapshot_id is not null then
      update public.panol_envio_items
         set obra_snapshot_item_id = v_snapshot_id
       where id = new.id
         and obra_snapshot_item_id is null;
    end if;
  end if;

  if v_snapshot_id is null then
    return new;
  end if;

  v_envio_id := new.envio_id;
  v_estado_snapshot := public.panol_snapshot_estado_from_recepcion(new.estado);

  select * into v_s from public.panol_obra_materiales_snapshot where id = v_snapshot_id;
  if not found then
    return new;
  end if;

  if v_estado_snapshot is not null and v_s.obra_id is not null then
    -- Otro aviso que cae sobre un renglón que ya entró: se pasa al resto
    -- pendiente de esa misma necesidad, si lo hay. Si no, se comporta como antes.
    -- Sólo si el renglón ya entró por OTRO aviso: el renglón que acaba de
    -- crear panol_separar_recepcion_otra_sede todavía no tiene aviso y es
    -- justamente el destino de éste.
    if public.panol_renglon_protegido(v_s.estado, v_s.recepcion_estado, v_s.source, v_s.cantidad_egresada)
       and v_s.panol_envio_item_id is not null
       and v_s.panol_envio_item_id <> new.id then
      select r.id into v_resto_id
        from public.panol_obra_materiales_snapshot r
       where r.obra_id = v_s.obra_id
         and r.id <> v_s.id
         and coalesce(r.requisito_material_id, r.material_id) is not distinct from coalesce(v_s.requisito_material_id, v_s.material_id)
         and coalesce(r.material_id, '00000000-0000-0000-0000-000000000000'::uuid) = coalesce(v_s.material_id, '00000000-0000-0000-0000-000000000000'::uuid)
         and lower(coalesce(r.estado, 'pendiente')) in ('pendiente', 'pedido', 'comprado')
         and r.panol_envio_item_id is null
         and coalesce(r.cantidad_egresada, 0) = 0
       -- Primero el resto de esta misma compra y el más nuevo: es el que dejó
       -- la recepción por menos (y no otro renglón del mismo producto).
       order by (r.purchase_request_item_id is not distinct from v_s.purchase_request_item_id) desc,
                r.created_at desc
       limit 1;
      if v_resto_id is not null then
        -- Re-dispara este trigger con el renglón correcto.
        update public.panol_envio_items set obra_snapshot_item_id = v_resto_id where id = new.id;
        return new;
      end if;
    end if;

    -- Recepción por menos: entra lo recibido y el resto queda como estaba.
    if not public.panol_renglon_protegido(v_s.estado, v_s.recepcion_estado, v_s.source, v_s.cantidad_egresada) then
      v_recibido := case
        when lower(coalesce(new.estado, '')) = 'parcial' then public.panol_numero_o_null(new.cantidad_recibida)
        else coalesce(public.panol_numero_o_null(new.cantidad_recibida), public.panol_numero_o_null(new.cantidad))
      end;
      if v_recibido is not null and v_recibido > 0 and v_s.cantidad > v_recibido then
        insert into public.panol_obra_materiales_snapshot
        select (jsonb_populate_record(
          null::public.panol_obra_materiales_snapshot,
          to_jsonb(v_s) || jsonb_build_object(
            'id', gen_random_uuid(),
            'cantidad', v_s.cantidad - v_recibido,
            'estado', case
              when lower(coalesce(v_s.estado, 'pendiente')) in ('pendiente', 'pedido', 'comprado') then coalesce(v_s.estado, 'pendiente')
              when v_s.purchase_request_item_id is not null then 'comprado'
              else 'pendiente'
            end,
            'panol_envio_id', null,
            'panol_envio_item_id', null,
            'recepcion_estado', null,
            'recepcion_cantidad_recibida', null,
            'recepcion_nota', null,
            'recepcion_updated_at', null,
            'created_at', now(),
            'updated_at', now()
          )
        )).*;
        update public.panol_obra_materiales_snapshot
           set cantidad = v_recibido
         where id = v_s.id;
      end if;
    end if;
  end if;

  update public.panol_obra_materiales_snapshot s
     set estado = case
           when s.estado = 'egresado' then s.estado
           when v_estado_snapshot is not null then v_estado_snapshot
           else s.estado
         end,
         panol_envio_id = coalesce(v_envio_id, s.panol_envio_id),
         panol_envio_item_id = new.id,
         recepcion_estado = new.estado,
         recepcion_cantidad_recibida = new.cantidad_recibida,
         recepcion_nota = new.nota,
         recepcion_updated_at = coalesce(new.marcado_at, new.updated_at, now()),
         updated_at = now()
   where s.id = v_snapshot_id;

  return new;
end;
$function$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Compras para stock: entran al stock al recibirlas
-- ─────────────────────────────────────────────────────────────────────────────

create or replace function public.panol_vincular_stock_al_recibir()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_envio public.panol_envios%rowtype;
  v_snapshot uuid;
  v_destino_stock boolean;
  v_cantidad_texto text;
  v_cantidad numeric;
begin
  if new.estado not in ('recibido', 'parcial') then
    return new;
  end if;
  -- Una compra que ya tiene su renglón en una obra la sincroniza
  -- sync_obra_snapshot_from_panol_item. Si la compra no tiene renglón
  -- (compra para stock), sigue y entra como stock general.
  if new.purchase_request_item_id is not null
     and new.obra_snapshot_item_id is null
     and exists (
       select 1 from public.panol_obra_materiales_snapshot s
        where s.purchase_request_item_id = new.purchase_request_item_id
     ) then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.obra_snapshot_item_id is not null
     and new.estado is not distinct from old.estado
     and new.cantidad_recibida is not distinct from old.cantidad_recibida then
    return new;
  end if;

  select * into v_envio from public.panol_envios where id = new.envio_id;
  if not found or v_envio.sede not in ('Pampa', 'Chubut') then
    return new;
  end if;
  v_snapshot := new.obra_snapshot_item_id;
  if v_snapshot is not null then
    select obra_id is null and source = 'stock_general' into v_destino_stock
      from public.panol_obra_materiales_snapshot where id = v_snapshot;
    if v_destino_stock is not true then return new; end if;
  elsif v_envio.obra_id is not null then
    return new;
  end if;

  if not public.can_receive_envio(v_envio.sede, auth.uid()) then
    raise exception 'Tu cuenta no puede recibir productos en %', v_envio.sede using errcode = '42501';
  end if;

  -- Un movimiento que ya apunta al aviso se reutiliza aunque el vínculo
  -- inverso se haya perdido. Esto evita duplicar existencias.
  if v_snapshot is null then
    select id into v_snapshot
      from public.panol_obra_materiales_snapshot
     where panol_envio_item_id = new.id and panol_envio_id = new.envio_id
     order by created_at desc, id
     limit 1;
    if found then
      new.obra_snapshot_item_id := v_snapshot;
      return new;
    end if;
  end if;

  v_cantidad_texto := replace(btrim(case when new.estado = 'parcial' then new.cantidad_recibida else coalesce(nullif(btrim(new.cantidad_recibida), ''), new.cantidad) end), ',', '.');
  if v_cantidad_texto is null or v_cantidad_texto !~ '^[0-9]+([.][0-9]+)?$' then
    raise exception 'Indicá la cantidad recibida de "%" para ingresarla al stock.', new.descripcion using errcode = '22023';
  end if;
  v_cantidad := v_cantidad_texto::numeric;
  if v_cantidad <= 0 then
    raise exception 'La cantidad recibida de "%" debe ser mayor a cero.', new.descripcion using errcode = '22023';
  end if;

  if v_snapshot is not null then
    -- Una recepción parcial cuenta lo que llegó. Al completarla, se cuenta
    -- el total del aviso cuando el renglón de stock todavía no tuvo salidas.
    update public.panol_obra_materiales_snapshot set cantidad = v_cantidad
     where id = v_snapshot and coalesce(cantidad_egresada, 0) = 0
       and estado <> 'egresado' and cantidad is distinct from v_cantidad;
    return new;
  end if;

  insert into public.panol_obra_materiales_snapshot (
    descripcion, codigo, cantidad, unidad, material_id, requisito_material_id,
    precio_unitario, moneda, source, tipo, tipo_label, estado, stock_sede,
    especificaciones, created_by, es_adicional, stock_nota
  ) values (
    new.descripcion, new.codigo, v_cantidad, coalesce(nullif(btrim(new.unidad), ''), 'unidad'),
    new.material_id, coalesce(new.requisito_material_id, new.material_id), new.precio_unitario, new.moneda,
    'stock_general', 'stock_general', 'Stock general', 'pendiente', v_envio.sede,
    coalesce(new.especificaciones, '{}'::jsonb), auth.uid(), false,
    case when new.purchase_request_item_id is not null then 'Compra para stock' else null end
  ) returning id into v_snapshot;

  new.obra_snapshot_item_id := v_snapshot;
  return new;
end;
$function$;
