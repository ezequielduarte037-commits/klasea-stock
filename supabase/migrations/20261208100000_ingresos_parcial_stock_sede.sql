-- Ingresos (08/12/2026), encontrados en la revisión por circuito:
-- 1. sync_obra_snapshot_from_panol_item: el mismo aviso que completa o corrige un
--    parcial (el mostrador manda la cantidad acumulada) pasa la diferencia entre el
--    renglón recibido y el resto pendiente. Antes se quedaba en lo primero que llegó.
-- 2. panol_vincular_stock_al_recibir: una compra para stock que se completa después
--    de un retiro suma la diferencia, en vez de quedar igual.
-- 3. panol_snapshot_sede_por_linea: lo que entra recibido (remito, aviso, traslado)
--    o egresado queda en la sede real; antes un remito de obra 85 recibido en Chubut
--    se anotaba en Pampa y se duplicaba.
begin;
CREATE OR REPLACE FUNCTION public.sync_obra_snapshot_from_panol_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_snapshot_id uuid;
  v_envio_id uuid;
  v_estado_snapshot text;
  v_s public.panol_obra_materiales_snapshot%rowtype;
  v_resto_id uuid;
  v_recibido numeric;
  v_antes numeric;
  v_dif numeric;
  v_resto public.panol_obra_materiales_snapshot%rowtype;
  v_toma numeric;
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

    -- El MISMO aviso cambia lo recibido (completa un parcial o lo corrige):
    -- el mostrador manda la cantidad acumulada. La diferencia pasa entre este
    -- renglón y el resto que dejó la recepción por menos.
    if tg_op = 'UPDATE'
       and public.panol_renglon_protegido(v_s.estado, v_s.recepcion_estado, v_s.source, v_s.cantidad_egresada)
       and v_s.panol_envio_item_id = new.id then
      v_recibido := case
        when lower(coalesce(new.estado, '')) = 'parcial' then public.panol_numero_o_null(new.cantidad_recibida)
        else coalesce(public.panol_numero_o_null(new.cantidad_recibida), public.panol_numero_o_null(new.cantidad))
      end;
      v_antes := case
        when lower(coalesce(old.estado, '')) = 'parcial' then public.panol_numero_o_null(old.cantidad_recibida)
        when lower(coalesce(old.estado, '')) = 'recibido' then coalesce(public.panol_numero_o_null(old.cantidad_recibida), public.panol_numero_o_null(old.cantidad))
        else null
      end;
      v_dif := v_recibido - v_antes;
      if v_dif is not null and v_dif <> 0 and v_recibido > 0 then
        select r.* into v_resto
          from public.panol_obra_materiales_snapshot r
         where r.obra_id = v_s.obra_id
           and r.id <> v_s.id
           and coalesce(r.requisito_material_id, r.material_id) is not distinct from coalesce(v_s.requisito_material_id, v_s.material_id)
           and coalesce(r.material_id, '00000000-0000-0000-0000-000000000000'::uuid) = coalesce(v_s.material_id, '00000000-0000-0000-0000-000000000000'::uuid)
           and lower(coalesce(r.estado, 'pendiente')) in ('pendiente', 'pedido', 'comprado')
           and r.panol_envio_item_id is null
           and coalesce(r.cantidad_egresada, 0) = 0
         order by (r.purchase_request_item_id is not distinct from v_s.purchase_request_item_id) desc,
                  r.created_at desc
         limit 1;
        if v_dif > 0 then
          -- Llegó más: sale del resto pendiente y entra a este renglón.
          if v_resto.id is not null then
            v_toma := least(v_dif, v_resto.cantidad);
            if v_resto.cantidad - v_toma <= 0 then
              delete from public.panol_obra_materiales_snapshot where id = v_resto.id;
            else
              update public.panol_obra_materiales_snapshot set cantidad = cantidad - v_toma where id = v_resto.id;
            end if;
          end if;
          update public.panol_obra_materiales_snapshot set cantidad = cantidad + v_dif where id = v_s.id;
        elsif coalesce(v_s.cantidad_egresada, 0) = 0 and v_s.cantidad + v_dif > 0 then
          -- Se corrigió para abajo y no se retiró nada: lo que sobra vuelve al resto.
          update public.panol_obra_materiales_snapshot set cantidad = cantidad + v_dif where id = v_s.id;
          if v_resto.id is not null then
            update public.panol_obra_materiales_snapshot set cantidad = cantidad - v_dif where id = v_resto.id;
          else
            insert into public.panol_obra_materiales_snapshot
            select (jsonb_populate_record(
              null::public.panol_obra_materiales_snapshot,
              to_jsonb(v_s) || jsonb_build_object(
                'id', gen_random_uuid(),
                'cantidad', -v_dif,
                'estado', case when v_s.purchase_request_item_id is not null then 'comprado' else 'pendiente' end,
                'panol_envio_id', null, 'panol_envio_item_id', null,
                'recepcion_estado', null, 'recepcion_cantidad_recibida', null,
                'recepcion_nota', null, 'recepcion_updated_at', null,
                'cantidad_egresada', 0,
                'created_at', now(), 'updated_at', now()
              )
            )).*;
          end if;
        end if;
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

CREATE OR REPLACE FUNCTION public.panol_vincular_stock_al_recibir()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_antes numeric;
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
    -- Si el aviso ya había entrado, se suma o resta sólo la diferencia: así
    -- completar un parcial después de un retiro no pierde lo que llegó.
    v_antes := case
      when tg_op <> 'UPDATE' then null
      when old.estado = 'parcial' then public.panol_numero_o_null(old.cantidad_recibida)
      when old.estado = 'recibido' then coalesce(public.panol_numero_o_null(old.cantidad_recibida), public.panol_numero_o_null(old.cantidad))
      else null
    end;
    if v_antes is not null then
      update public.panol_obra_materiales_snapshot set cantidad = cantidad + (v_cantidad - v_antes)
       where id = v_snapshot and estado <> 'egresado'
         and v_cantidad <> v_antes and cantidad + (v_cantidad - v_antes) >= 0;
    else
      update public.panol_obra_materiales_snapshot set cantidad = v_cantidad
       where id = v_snapshot and coalesce(cantidad_egresada, 0) = 0
         and estado <> 'egresado' and cantidad is distinct from v_cantidad;
    end if;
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

-- Sede por línea sólo para lo que todavía no está físicamente en un pañol:
-- un renglón que entra recibido (remito, aviso, traslado) o egresado queda
-- en la sede donde realmente está.
create or replace function public.panol_snapshot_sede_por_linea()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare v_cod text;
begin
  if new.obra_id is not null
     and not (coalesce(new.stock_sede, '') <> ''
              and (lower(coalesce(new.recepcion_estado, '')) in ('recibido', 'parcial')
                   or lower(coalesce(new.estado, '')) in ('en_panol', 'recibido', 'parcial', 'egresado'))) then
    select codigo into v_cod from public.produccion_obras where id = new.obra_id;
    if v_cod is not null then
      new.stock_sede := case when split_part(v_cod,'-',1) = '85' then 'Pampa' else 'Chubut' end;
    end if;
  end if;
  return new;
end $function$;
commit;
