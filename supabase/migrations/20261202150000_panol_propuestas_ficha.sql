begin;

-- La cotización sugerida no modifica el costo del movimiento ni el catálogo.
alter table public.panol_obra_materiales_snapshot add column if not exists propuesta_ficha jsonb;
alter table public.panol_envio_items add column if not exists propuesta_ficha jsonb;

-- En un aviso sin obra, el movimiento puede nacer recién al recibirlo.
create or replace function public.panol_copiar_propuesta_al_recibir()
returns trigger language plpgsql set search_path = public as $$
begin
  update public.panol_obra_materiales_snapshot set propuesta_ficha = new.propuesta_ficha
   where id = new.obra_snapshot_item_id and material_id is null and requisito_material_id is null
     and propuesta_ficha is null;
  return new;
end;
$$;
create trigger panol_copiar_propuesta_al_recibir after insert or update on public.panol_envio_items
  for each row when (new.propuesta_ficha is not null and new.obra_snapshot_item_id is not null)
  execute function public.panol_copiar_propuesta_al_recibir();

create or replace function public.panol_crear_envio(
  p_titulo text,
  p_sede text,
  p_prioridad text default 'media',
  p_obra_id uuid default null,
  p_destino text default null,
  p_observaciones text default null,
  p_origen text default 'manual',
  p_purchase_request_id uuid default null,
  p_items jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_envio uuid;
  v_item_id uuid;
  v_it jsonb;
  v_pri uuid;
  v_snapshot uuid;
  v_precio numeric;
  v_moneda text;
  v_codigo text;
  v_obra_item uuid;
  v_material uuid;
  v_cantidad numeric;
  v_recepcion_estado text;
  v_request_es_adicional boolean := false;
  v_item_es_adicional boolean := false;
begin
  if p_sede not in ('Pampa','Chubut') then
    raise exception 'Sede invalida: %', p_sede;
  end if;

  if not public.can_create_panol_envio(p_sede, v_uid) then
    raise exception 'Sin permiso para crear ingresos a Panol';
  end if;

  if p_purchase_request_id is not null then
    select coalesce(pr.es_adicional, false)
      into v_request_es_adicional
      from public.purchase_requests pr
     where pr.id = p_purchase_request_id;
  end if;

  insert into public.panol_envios(origen, purchase_request_id, titulo, obra_id, sede, destino, prioridad, observaciones, estado, recibido_por, recibido_at, created_by)
  values (
    coalesce(p_origen, 'manual'),
    p_purchase_request_id,
    p_titulo,
    p_obra_id,
    p_sede,
    p_destino,
    coalesce(p_prioridad, 'media'),
    p_observaciones,
    case when p_origen = 'remito' then 'recibido' else 'enviado' end,
    case when p_origen = 'remito' then v_uid else null end,
    case when p_origen = 'remito' then now() else null end,
    v_uid
  )
  returning id into v_envio;

  for v_it in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) loop
    v_pri := nullif(v_it->>'purchase_request_item_id', '')::uuid;
    v_snapshot := nullif(v_it->>'obra_snapshot_item_id', '')::uuid;
    v_obra_item := coalesce(nullif(v_it->>'obra_id', '')::uuid, p_obra_id);
    v_material := nullif(v_it->>'material_id', '')::uuid;
    v_precio := nullif(v_it->>'precio_unitario', '')::numeric;
    v_moneda := nullif(upper(v_it->>'moneda'), '');
    v_codigo := nullif(upper(btrim(v_it->>'codigo')), '');
    v_recepcion_estado := coalesce(nullif(v_it->>'recepcion_estado', ''), case when p_origen = 'remito' then 'recibido' else 'pendiente' end);
    v_item_es_adicional := coalesce(nullif(v_it->>'es_adicional', '')::boolean, v_request_es_adicional, false);

    if v_pri is not null then
      select coalesce(pr.es_adicional, v_item_es_adicional)
        into v_item_es_adicional
        from public.purchase_request_items pri
        join public.purchase_requests pr on pr.id = pri.request_id
       where pri.id = v_pri;
    end if;

    if v_recepcion_estado not in ('pendiente','recibido','parcial','sin_info','falta_stock','rechazado') then
      v_recepcion_estado := 'pendiente';
    end if;

    v_cantidad := null;
    if nullif(v_it->>'cantidad', '') is not null
       and replace(v_it->>'cantidad', ',', '.') ~ '^[0-9]+(\.[0-9]+)?$' then
      v_cantidad := replace(v_it->>'cantidad', ',', '.')::numeric;
    end if;

    if v_snapshot is null and v_pri is not null then
      select s.id
        into v_snapshot
        from public.panol_obra_materiales_snapshot s
       where s.purchase_request_item_id = v_pri
       order by s.created_at desc
       limit 1;
    end if;

    if v_snapshot is null and (v_obra_item is not null or p_origen = 'remito') then
      insert into public.panol_obra_materiales_snapshot(
        obra_id,
        material_id,
        descripcion,
        codigo,
        cantidad,
        unidad,
        proveedor,
        rubro,
        tipo,
        tipo_label,
        precio_unitario,
        moneda,
        notas,
        source,
        estado,
        purchase_request_id,
        purchase_request_item_id,
        recepcion_estado,
        recepcion_cantidad_recibida,
        recepcion_nota,
        recepcion_updated_at,
        stock_sede,
        stock_nota,
        es_adicional
      )
      values (
        v_obra_item,
        v_material,
        coalesce(nullif(v_it->>'descripcion', ''), '(sin descripcion)'),
        v_codigo,
        v_cantidad,
        coalesce(nullif(v_it->>'unidad', ''), 'unidad'),
        nullif(v_it->>'proveedor', ''),
        nullif(v_it->>'rubro', ''),
        coalesce(
          nullif(v_it->>'tipo', ''),
          case when v_obra_item is null then 'stock_general' when p_origen = 'remito' then 'remito' else 'manual' end
        ),
        coalesce(
          nullif(v_it->>'tipo_label', ''),
          case when v_obra_item is null then 'Stock general' when p_origen = 'remito' then 'Remito' else 'Manual' end
        ),
        v_precio,
        case when v_moneda in ('ARS','USD') then v_moneda else null end,
        nullif(v_it->>'notas', ''),
        coalesce(p_origen, 'manual'),
        'en_panol',
        p_purchase_request_id,
        v_pri,
        v_recepcion_estado,
        case when v_recepcion_estado in ('recibido','parcial') then nullif(v_it->>'cantidad', '') else null end,
        p_observaciones,
        now(),
        p_sede,
        p_titulo,
        v_item_es_adicional
      )
      returning id into v_snapshot;
    end if;

    insert into public.panol_envio_items(
      envio_id, purchase_request_item_id, obra_snapshot_item_id,
      material_id,
      propuesta_ficha, codigo, descripcion, cantidad, unidad, precio_unitario, moneda, estado, cantidad_recibida
    )
    values (
      v_envio,
      v_pri,
      v_snapshot,
      v_material,
      case when v_material is null and jsonb_typeof(v_it->'propuesta_ficha') = 'object'
           then v_it->'propuesta_ficha' end,
      v_codigo,
      coalesce(nullif(v_it->>'descripcion', ''), '(sin descripcion)'),
      v_it->>'cantidad',
      coalesce(nullif(v_it->>'unidad', ''), 'unidad'),
      v_precio,
      case when v_moneda in ('ARS','USD') then v_moneda else null end,
      v_recepcion_estado,
      case when v_recepcion_estado in ('recibido','parcial') then nullif(v_it->>'cantidad', '') else null end
    )
    returning id into v_item_id;

    if v_pri is not null then
      update public.purchase_request_items
         set status = 'en_panol',
             updated_at = now()
       where id = v_pri
         and status in ('pendiente','pedido','comprado');
    end if;

    if v_snapshot is not null then
      update public.panol_obra_materiales_snapshot
         set estado = 'en_panol',
             purchase_request_id = coalesce(p_purchase_request_id, purchase_request_id),
             purchase_request_item_id = coalesce(v_pri, purchase_request_item_id),
             panol_envio_id = v_envio,
             panol_envio_item_id = v_item_id,
             recepcion_estado = v_recepcion_estado,
             recepcion_cantidad_recibida = case when v_recepcion_estado in ('recibido','parcial') then coalesce(nullif(v_it->>'cantidad', ''), recepcion_cantidad_recibida) else recepcion_cantidad_recibida end,
             recepcion_nota = coalesce(p_observaciones, recepcion_nota),
             recepcion_updated_at = now(),
             stock_sede = coalesce(stock_sede, p_sede),
             es_adicional = v_item_es_adicional,
             updated_at = now()
       where id = v_snapshot;
    end if;
  end loop;

  insert into public.panol_envio_eventos(envio_id, tipo, estado_nuevo, nota, actor_id)
  values (v_envio, 'creado', case when p_origen = 'remito' then 'recibido' else 'enviado' end, p_observaciones, v_uid);

  return v_envio;
end;
$$;

create or replace function public.panol_puede_confirmar_ficha()
returns boolean language sql stable security invoker set search_path = public as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and coalesce(activo,true) and not coalesce(is_demo,false)
      and (coalesce(is_admin,false) or role::text in ('tecnica','admin'))
  );
$$;

-- La misma regla para las fichas provisorias anteriores cuando se revisan desde el catálogo.
create or replace function public.panol_productos_revision_guardar()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.revisado is true and old.revisado is not true and new.es_consumible is not true
     and not public.panol_puede_confirmar_ficha() and exists (
       select 1 from public.profiles p where p.role::text='panol' and (p.id=old.created_by or p.id=auth.uid())
     ) then
    raise exception 'La ficha debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  return new;
end;
$$;

-- Protege también el vínculo si la acción viene de otra pantalla de stock.
create or replace function public.panol_guardar_revision_propuesta()
returns trigger language plpgsql set search_path = public as $$
begin
  if old.material_id is null and old.propuesta_ficha is not null and new.material_id is not null
     and not public.panol_puede_confirmar_ficha() then
    raise exception 'La propuesta debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  return new;
end;
$$;
create trigger panol_guardar_revision_propuesta before update of material_id
on public.panol_obra_materiales_snapshot for each row execute function public.panol_guardar_revision_propuesta();

-- Vincular o crear y vincular es una única operación. Una revisión concurrente
-- hace fallar la transacción entera antes de dejar una ficha huérfana.
create or replace function public.panol_resolver_producto_propuesto(
  p_ids uuid[], p_material_id uuid, p_ficha jsonb, p_categoria_id uuid
) returns uuid language plpgsql security invoker set search_path = public as $$
declare
  v_material uuid;
  v_pendientes integer;
  v_precio numeric;
begin
  if not public.panol_puede_confirmar_ficha() then
    raise exception 'La propuesta debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  if coalesce(cardinality(p_ids),0) = 0 or (p_material_id is null) = (p_ficha is null) then
    raise exception 'Elegí un producto existente o revisá la ficha para crear.';
  end if;
  perform id from public.panol_obra_materiales_snapshot
    where id = any(p_ids) and material_id is null and requisito_material_id is null
    order by id for update;
  get diagnostics v_pendientes = row_count;
  if v_pendientes <> cardinality(p_ids) then
    raise exception 'Cambiaron los movimientos pendientes. Actualizá la bandeja.';
  end if;

  if p_material_id is null then
    if length(btrim(coalesce(p_ficha->>'descripcion',''))) < 4 then
      raise exception 'Completá la descripción del producto.';
    end if;
    v_precio := nullif(p_ficha->>'precio_unitario','')::numeric;
    if v_precio < 0 or (v_precio is not null and coalesce(p_ficha->>'moneda','ARS') not in ('ARS','USD')) then
      raise exception 'Revisá el precio y la moneda.';
    end if;
    insert into public.panol_materiales
      (descripcion, codigo, unidad_medida, categoria_id, proveedor, precio_unitario, moneda, notas, origen, revisado, activo)
    values
      (btrim(p_ficha->>'descripcion'),nullif(upper(btrim(p_ficha->>'codigo')),''),
       coalesce(nullif(btrim(p_ficha->>'unidad'),''),'unidad'),p_categoria_id,nullif(btrim(p_ficha->>'proveedor'),''),
       v_precio,coalesce(nullif(p_ficha->>'moneda',''),'ARS'),nullif(btrim(p_ficha->>'notas'),''),
       -- El vínculo confirma el alta. Estandarización sigue pendiente por modelo.
       'remito',exists(select 1 from public.profiles where id=auth.uid() and role::text='panol'),true)
    returning id into v_material;
  else
    select id into strict v_material from public.panol_materiales
      where id = p_material_id and activo is not false and es_requisito is not true for share;
  end if;
  update public.panol_obra_materiales_snapshot set material_id = v_material where id = any(p_ids);
  get diagnostics v_pendientes = row_count;
  if v_pendientes <> cardinality(p_ids) then
    raise exception 'No se pudieron vincular todos los movimientos.';
  end if;
  return v_material;
end;
$$;

create or replace function public.panol_confirmar_producto_catalogo(p_material_id uuid)
returns boolean language plpgsql security definer set search_path=public as $$
declare v_material record;
begin
  if not public.panol_puede_confirmar_ficha() then
    raise exception 'La ficha debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  select * into v_material from public.panol_materiales where id=p_material_id for update;
  if not found or v_material.es_requisito is true or v_material.activo is false then
    raise exception 'No se encontró un producto activo para confirmar.';
  end if;
  if v_material.revisado is true then return false; end if;
  update public.panol_materiales set revisado=true where id=p_material_id;
  return true;
end;
$$;
revoke all on function public.panol_confirmar_producto_catalogo(uuid) from public,anon;
grant execute on function public.panol_confirmar_producto_catalogo(uuid) to authenticated;

revoke all on function public.panol_guardar_revision_propuesta(), public.panol_copiar_propuesta_al_recibir() from public, anon, authenticated;
revoke all on function public.panol_resolver_producto_propuesto(uuid[],uuid,jsonb,uuid), public.panol_puede_confirmar_ficha() from public, anon;
grant execute on function public.panol_resolver_producto_propuesto(uuid[],uuid,jsonb,uuid), public.panol_puede_confirmar_ficha() to authenticated;
notify pgrst, 'reload schema';
commit;
