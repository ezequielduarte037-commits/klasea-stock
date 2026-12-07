CREATE OR REPLACE FUNCTION public.panol_promover_candidato(p_id uuid, p_accion text, p_material_id uuid DEFAULT NULL::uuid, p_categoria_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_accion text := lower(btrim(coalesce(p_accion, '')));
  v_c record;
  v_material uuid;
begin
  if not (public.is_panol_manager(v_uid) or public.is_purchase_user(v_uid)) then
    raise exception 'Sin permiso para promover candidatos';
  end if;

  if v_accion not in ('vincular','crear','descartar') then
    raise exception 'Accion invalida: %', p_accion;
  end if;

  select *
    into v_c
  from public.panol_material_candidatos
  where id = p_id
  for update;

  if not found then
    raise exception 'Candidato inexistente';
  end if;

  if v_accion = 'descartar' then
    update public.panol_material_candidatos
    set estado = 'descartado'
    where id = p_id;

    return null;
  end if;

  if v_accion = 'vincular' then
    if p_material_id is null then
      raise exception 'Falta material_id para vincular';
    end if;

    if not exists (select 1 from public.panol_materiales where id = p_material_id) then
      raise exception 'Material inexistente';
    end if;

    update public.panol_material_candidatos
    set estado = 'vinculado',
        material_id = p_material_id
    where id = p_id;

    if v_c.precio_unitario is not null then
      insert into public.panol_precios(material_id, precio_unitario, moneda, fuente, fecha)
      values (
        p_material_id,
        v_c.precio_unitario,
        case when v_c.moneda in ('ARS','USD') then v_c.moneda else null end,
        'candidato',
        current_date
      );
    end if;

    return p_material_id;
  end if;

  insert into public.panol_materiales(
    descripcion,
    codigo,
    unidad_medida,
    categoria_id,
    precio_unitario,
    moneda,
    revisado,
    origen,
    activo
  )
  values (
    coalesce(nullif(btrim(v_c.descripcion), ''), 'Material sin descripcion'),
    nullif(btrim(coalesce(v_c.codigo, '')), ''),
    nullif(btrim(coalesce(v_c.unidad, '')), ''),
    p_categoria_id,
    v_c.precio_unitario,
    case when v_c.moneda in ('ARS','USD') then v_c.moneda else null end,
    false,
    case when v_c.fuente = 'panol_envio' then 'panol' else 'compras' end,
    true
  )
  returning id into v_material;

  update public.panol_material_candidatos
  set estado = 'creado',
      material_id = v_material
  where id = p_id;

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

  return v_material;
end;
$function$;
