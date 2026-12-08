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
