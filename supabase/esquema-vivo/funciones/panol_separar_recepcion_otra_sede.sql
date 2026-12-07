CREATE OR REPLACE FUNCTION public.panol_separar_recepcion_otra_sede()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sede text;
  v_snapshot_id uuid;
  v_previo public.panol_obra_materiales_snapshot%rowtype;
  v_nuevo uuid;
  v_cantidad numeric;
begin
  if new.estado not in ('recibido', 'parcial') then
    return new;
  end if;

  select e.sede into v_sede
    from public.panol_envios e
   where e.id = new.envio_id;
  if v_sede not in ('Pampa', 'Chubut') then
    return new;
  end if;

  v_snapshot_id := new.obra_snapshot_item_id;
  if v_snapshot_id is null and new.purchase_request_item_id is not null then
    select s.id into v_snapshot_id
      from public.panol_obra_materiales_snapshot s
     where s.purchase_request_item_id = new.purchase_request_item_id
     order by s.created_at desc
     limit 1;
  end if;
  if v_snapshot_id is null then
    return new;
  end if;

  if not public.panol_snapshot_ocupado_en_otra_sede(v_snapshot_id, v_sede, new.id) then
    new.obra_snapshot_item_id := v_snapshot_id;
    return new;
  end if;

  select * into v_previo
    from public.panol_obra_materiales_snapshot
   where id = v_snapshot_id;
  if not found then
    return new;
  end if;

  v_cantidad := v_previo.cantidad;
  begin
    if nullif(btrim(coalesce(new.cantidad, '')), '') is not null
       and replace(new.cantidad, ',', '.') ~ '^[0-9]+(\.[0-9]+)?$' then
      v_cantidad := replace(new.cantidad, ',', '.')::numeric;
    end if;
  exception when others then
    v_cantidad := v_previo.cantidad;
  end;

  insert into public.panol_obra_materiales_snapshot (
    obra_id, obra_origen_id, material_id, requisito_material_id,
    descripcion, codigo, cantidad, unidad, proveedor, rubro,
    tipo, tipo_label, precio_unitario, moneda, notas, source,
    estado, purchase_request_id, purchase_request_item_id,
    recepcion_estado, recepcion_cantidad_recibida, recepcion_nota,
    recepcion_updated_at, stock_sede, stock_nota, es_adicional,
    variante, especificaciones
  ) values (
    v_previo.obra_id, v_previo.obra_origen_id, v_previo.material_id, v_previo.requisito_material_id,
    coalesce(nullif(btrim(new.descripcion), ''), v_previo.descripcion),
    coalesce(nullif(btrim(new.codigo), ''), v_previo.codigo),
    v_cantidad,
    coalesce(nullif(btrim(new.unidad), ''), v_previo.unidad, 'unidad'),
    v_previo.proveedor, v_previo.rubro,
    coalesce(v_previo.tipo, 'remito'),
    coalesce(v_previo.tipo_label, 'Remito'),
    v_previo.precio_unitario, v_previo.moneda, v_previo.notas,
    coalesce(v_previo.source, 'remito'),
    'en_panol',
    v_previo.purchase_request_id, coalesce(new.purchase_request_item_id, v_previo.purchase_request_item_id),
    new.estado,
    new.cantidad_recibida,
    new.nota,
    now(),
    v_sede,
    v_sede,
    v_previo.es_adicional,
    v_previo.variante,
    coalesce(v_previo.especificaciones, '{}'::jsonb)
  ) returning id into v_nuevo;

  new.obra_snapshot_item_id := v_nuevo;
  return new;
end;
$function$;
