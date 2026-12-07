CREATE OR REPLACE FUNCTION public.panol_cosechar_candidatos()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_total integer := 0;
  v_added integer := 0;
  v_c record;
  v_matches uuid[];
  v_material uuid;
begin
  if not (public.is_panol_manager(v_uid) or public.is_purchase_user(v_uid)) then
    raise exception 'Sin permiso para cosechar candidatos';
  end if;

  create temporary table if not exists panol_candidatos_nuevos (
    id uuid primary key
  ) on commit drop;

  truncate table panol_candidatos_nuevos;

  with ins as (
    insert into public.panol_material_candidatos (
      fuente, fuente_item_id, descripcion, codigo, unidad, cantidad,
      precio_unitario, moneda, obra_codigo, modelo, nota
    )
    select
      'compras_pedido',
      it.id,
      nullif(btrim(it.description), ''),
      null,
      nullif(btrim(coalesce(it.unit, 'unidad')), ''),
      nullif(btrim(coalesce(it.quantity, '')), ''),
      null,
      null,
      po.codigo,
      case
        when regexp_replace(split_part(coalesce(po.codigo, ''), '-', 1), '^K', '', 'i') in ('37','52','55')
          then regexp_replace(split_part(coalesce(po.codigo, ''), '-', 1), '^K', '', 'i')
        else null
      end,
      it.notes
    from public.purchase_request_items it
    join public.purchase_requests pr on pr.id = it.request_id
    left join public.produccion_obras po on po.id = pr.project_id
    where not exists (
      select 1
      from public.panol_material_candidatos c
      where c.fuente = 'compras_pedido'
        and c.fuente_item_id = it.id
    )
    on conflict (fuente, fuente_item_id) do nothing
    returning id
  )
  insert into panol_candidatos_nuevos(id)
  select id from ins;

  get diagnostics v_added = row_count;
  v_total := v_total + v_added;

  if to_regclass('public.purchase_log_items') is not null then
    if exists (
      select 1 from information_schema.columns
      where table_schema = 'public'
        and table_name = 'purchase_log'
        and column_name = 'project_id'
    ) then
      with ins as (
        insert into public.panol_material_candidatos (
          fuente, fuente_item_id, descripcion, codigo, unidad, cantidad,
          precio_unitario, moneda, obra_codigo, modelo, nota
        )
        select
          'compras_carga',
          it.id,
          nullif(btrim(it.descripcion), ''),
          nullif(btrim(coalesce(it.codigo, '')), ''),
          nullif(btrim(coalesce(it.unidad, 'unidad')), ''),
          nullif(btrim(coalesce(it.cantidad, '')), ''),
          it.precio_unitario,
          case when it.moneda in ('ARS','USD') then it.moneda else null end,
          po.codigo,
          case
            when regexp_replace(split_part(coalesce(po.codigo, ''), '-', 1), '^K', '', 'i') in ('37','52','55')
              then regexp_replace(split_part(coalesce(po.codigo, ''), '-', 1), '^K', '', 'i')
            else null
          end,
          null
        from public.purchase_log_items it
        join public.purchase_log l on l.id = it.log_id
        left join public.produccion_obras po on po.id = l.project_id
        where not exists (
          select 1
          from public.panol_material_candidatos c
          where c.fuente = 'compras_carga'
            and c.fuente_item_id = it.id
        )
        on conflict (fuente, fuente_item_id) do nothing
        returning id
      )
      insert into panol_candidatos_nuevos(id)
      select id from ins;
    else
      with ins as (
        insert into public.panol_material_candidatos (
          fuente, fuente_item_id, descripcion, codigo, unidad, cantidad,
          precio_unitario, moneda, obra_codigo, modelo, nota
        )
        select
          'compras_carga',
          it.id,
          nullif(btrim(it.descripcion), ''),
          nullif(btrim(coalesce(it.codigo, '')), ''),
          nullif(btrim(coalesce(it.unidad, 'unidad')), ''),
          nullif(btrim(coalesce(it.cantidad, '')), ''),
          it.precio_unitario,
          case when it.moneda in ('ARS','USD') then it.moneda else null end,
          null,
          null,
          null
        from public.purchase_log_items it
        where not exists (
          select 1
          from public.panol_material_candidatos c
          where c.fuente = 'compras_carga'
            and c.fuente_item_id = it.id
        )
        on conflict (fuente, fuente_item_id) do nothing
        returning id
      )
      insert into panol_candidatos_nuevos(id)
      select id from ins;
    end if;

    get diagnostics v_added = row_count;
    v_total := v_total + v_added;
  end if;

  if to_regclass('public.panol_envio_items') is not null and to_regclass('public.panol_envios') is not null then
    if exists (
      select 1 from information_schema.columns
      where table_schema = 'public'
        and table_name = 'panol_envios'
        and column_name = 'purchase_log_id'
    ) then
      with ins as (
        insert into public.panol_material_candidatos (
          fuente, fuente_item_id, descripcion, codigo, unidad, cantidad,
          precio_unitario, moneda, obra_codigo, modelo, nota
        )
        select
          'panol_envio',
          it.id,
          nullif(btrim(it.descripcion), ''),
          nullif(btrim(coalesce(it.codigo, '')), ''),
          nullif(btrim(coalesce(it.unidad, 'unidad')), ''),
          nullif(btrim(coalesce(it.cantidad, '')), ''),
          it.precio_unitario,
          case when it.moneda in ('ARS','USD') then it.moneda else null end,
          coalesce(po.codigo, e.destino),
          case
            when regexp_replace(split_part(coalesce(po.codigo, e.destino, ''), '-', 1), '^K', '', 'i') in ('37','52','55')
              then regexp_replace(split_part(coalesce(po.codigo, e.destino, ''), '-', 1), '^K', '', 'i')
            else null
          end,
          it.nota
        from public.panol_envio_items it
        join public.panol_envios e on e.id = it.envio_id
        left join public.produccion_obras po on po.id = e.obra_id
        where e.purchase_log_id is null
          and not exists (
            select 1
            from public.panol_material_candidatos c
            where c.fuente = 'panol_envio'
              and c.fuente_item_id = it.id
          )
        on conflict (fuente, fuente_item_id) do nothing
        returning id
      )
      insert into panol_candidatos_nuevos(id)
      select id from ins;
    else
      with ins as (
        insert into public.panol_material_candidatos (
          fuente, fuente_item_id, descripcion, codigo, unidad, cantidad,
          precio_unitario, moneda, obra_codigo, modelo, nota
        )
        select
          'panol_envio',
          it.id,
          nullif(btrim(it.descripcion), ''),
          nullif(btrim(coalesce(it.codigo, '')), ''),
          nullif(btrim(coalesce(it.unidad, 'unidad')), ''),
          nullif(btrim(coalesce(it.cantidad, '')), ''),
          it.precio_unitario,
          case when it.moneda in ('ARS','USD') then it.moneda else null end,
          coalesce(po.codigo, e.destino),
          case
            when regexp_replace(split_part(coalesce(po.codigo, e.destino, ''), '-', 1), '^K', '', 'i') in ('37','52','55')
              then regexp_replace(split_part(coalesce(po.codigo, e.destino, ''), '-', 1), '^K', '', 'i')
            else null
          end,
          it.nota
        from public.panol_envio_items it
        join public.panol_envios e on e.id = it.envio_id
        left join public.produccion_obras po on po.id = e.obra_id
        where not exists (
          select 1
          from public.panol_material_candidatos c
          where c.fuente = 'panol_envio'
            and c.fuente_item_id = it.id
        )
        on conflict (fuente, fuente_item_id) do nothing
        returning id
      )
      insert into panol_candidatos_nuevos(id)
      select id from ins;
    end if;

    get diagnostics v_added = row_count;
    v_total := v_total + v_added;
  end if;

  for v_c in
    select c.*
    from public.panol_material_candidatos c
    join panol_candidatos_nuevos n on n.id = c.id
    where c.estado = 'pendiente'
  loop
    select array_agg(m.id)
      into v_matches
    from public.panol_materiales m
    where coalesce(m.activo, true)
      and (
        (
          nullif(btrim(coalesce(v_c.codigo, '')), '') is not null
          and public.panol_material_norm(m.codigo) = public.panol_material_norm(v_c.codigo)
        )
        or (
          nullif(btrim(coalesce(v_c.descripcion, '')), '') is not null
          and public.panol_material_norm(m.descripcion) = public.panol_material_norm(v_c.descripcion)
        )
      );

    if coalesce(array_length(v_matches, 1), 0) = 1 then
      v_material := v_matches[1];

      update public.panol_material_candidatos
      set estado = 'vinculado',
          material_id = v_material
      where id = v_c.id;

      if v_c.precio_unitario is not null then
        insert into public.panol_precios(material_id, precio_unitario, moneda, fuente, fecha)
        values (
          v_material,
          v_c.precio_unitario,
          case when v_c.moneda in ('ARS','USD') then v_c.moneda else null end,
          'candidato',
          current_date
        );
      end if;
    end if;
  end loop;

  return v_total;
end;
$function$;
