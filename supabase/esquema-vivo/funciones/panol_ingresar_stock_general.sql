CREATE OR REPLACE FUNCTION public.panol_ingresar_stock_general(p_material_id uuid DEFAULT NULL::uuid, p_descripcion text DEFAULT NULL::text, p_codigo text DEFAULT NULL::text, p_cantidad numeric DEFAULT 1, p_unidad text DEFAULT 'unidad'::text, p_sede text DEFAULT NULL::text, p_nota text DEFAULT NULL::text, p_es_adicional boolean DEFAULT false)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_material record;
  v_id uuid;
  v_desc text := nullif(btrim(coalesce(p_descripcion, '')), '');
  v_sede text := nullif(btrim(coalesce(p_sede, '')), '');
begin
  select
    null::text as descripcion,
    null::text as codigo,
    null::text as unidad_medida,
    null::text as proveedor,
    null::numeric as precio_unitario,
    null::text as moneda
    into v_material;

  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;

  -- tecnica/oficina (is_panol_viewer) ahora también pueden ingresar (conteo físico)
  if not (
    public.is_panol_manager(v_uid)
    or public.is_panol_viewer(v_uid)
    or (v_sede is not null and public.can_receive_envio(v_sede, v_uid))
  ) then
    raise exception 'Sin permiso para ingresar stock general';
  end if;

  if coalesce(p_cantidad, 0) <= 0 then
    raise exception 'La cantidad debe ser mayor a cero';
  end if;

  if p_material_id is not null then
    select *
      into v_material
      from public.panol_materiales
     where id = p_material_id;
  end if;

  v_desc := coalesce(v_desc, nullif(btrim(coalesce(v_material.descripcion, '')), ''));
  if v_desc is null then
    raise exception 'Descripcion requerida';
  end if;

  insert into public.panol_obra_materiales_snapshot(
    obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor,
    rubro, tipo, tipo_label, precio_unitario, moneda, notas, source, estado,
    recepcion_estado, recepcion_updated_at, stock_sede, stock_nota, es_adicional
  )
  values (
    null,
    p_material_id,
    v_desc,
    coalesce(nullif(btrim(coalesce(p_codigo, '')), ''), v_material.codigo),
    p_cantidad,
    coalesce(nullif(btrim(coalesce(p_unidad, '')), ''), v_material.unidad_medida, 'unidad'),
    nullif(btrim(coalesce(v_material.proveedor, '')), ''),
    null,
    'stock_general',
    'Stock general',
    v_material.precio_unitario,
    v_material.moneda,
    nullif(btrim(coalesce(p_nota, '')), ''),
    'stock_general',
    'en_panol',
    'recibido',
    now(),
    v_sede,
    nullif(btrim(coalesce(p_nota, '')), ''),
    coalesce(p_es_adicional, false)
  )
  returning id into v_id;

  return v_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.panol_ingresar_stock_general(p_material_id uuid DEFAULT NULL::uuid, p_descripcion text DEFAULT NULL::text, p_codigo text DEFAULT NULL::text, p_cantidad numeric DEFAULT 1, p_unidad text DEFAULT 'unidad'::text, p_sede text DEFAULT NULL::text, p_nota text DEFAULT NULL::text, p_es_adicional boolean DEFAULT false, p_obra_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid(); v_material record; v_id uuid;
  v_desc text := nullif(btrim(coalesce(p_descripcion, '')), '');
  v_sede text := nullif(btrim(coalesce(p_sede, '')), '');
begin
  select null::text as descripcion, null::text as codigo, null::text as unidad_medida,
         null::text as proveedor, null::numeric as precio_unitario, null::text as moneda into v_material;
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not (public.is_panol_manager(v_uid) or (v_sede is not null and public.can_receive_envio(v_sede, v_uid)))
    then raise exception 'Sin permiso para ingresar stock'; end if;
  if coalesce(p_cantidad, 0) <= 0 then raise exception 'La cantidad debe ser mayor a cero'; end if;
  if p_material_id is not null then select * into v_material from public.panol_materiales where id = p_material_id; end if;
  v_desc := coalesce(v_desc, nullif(btrim(coalesce(v_material.descripcion, '')), ''));
  if v_desc is null then raise exception 'Descripcion requerida'; end if;
  insert into public.panol_obra_materiales_snapshot(
    obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor, rubro, tipo, tipo_label,
    precio_unitario, moneda, notas, source, estado, recepcion_estado, recepcion_updated_at, stock_sede, stock_nota, es_adicional
  ) values (
    p_obra_id, p_material_id, v_desc,
    coalesce(nullif(btrim(coalesce(p_codigo, '')), ''), v_material.codigo), p_cantidad,
    coalesce(nullif(btrim(coalesce(p_unidad, '')), ''), v_material.unidad_medida, 'unidad'),
    nullif(btrim(coalesce(v_material.proveedor, '')), ''), null,
    case when p_obra_id is not null then 'ingreso_obra' else 'stock_general' end,
    case when p_obra_id is not null then 'Ingreso directo a obra' else 'Stock general' end,
    v_material.precio_unitario, v_material.moneda, nullif(btrim(coalesce(p_nota, '')), ''),
    'stock_general', 'en_panol', 'recibido', now(), v_sede, nullif(btrim(coalesce(p_nota, '')), ''),
    coalesce(p_es_adicional, false)
  ) returning id into v_id;
  return v_id;
end; $function$;
