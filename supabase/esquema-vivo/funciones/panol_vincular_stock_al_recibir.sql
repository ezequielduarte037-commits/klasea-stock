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
