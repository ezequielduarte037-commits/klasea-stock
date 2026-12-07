CREATE OR REPLACE FUNCTION public.merge_material(p_keep uuid, p_drop uuid, p_nombre text DEFAULT NULL::text, p_categoria text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_drop public.panol_materiales%rowtype;
  v_cat uuid;
begin
  if p_keep is null or p_drop is null or p_keep = p_drop then
    return;
  end if;

  select * into v_drop from public.panol_materiales where id = p_drop;
  if not found then
    return;
  end if;

  if not exists (select 1 from public.panol_materiales where id = p_keep) then
    raise exception 'Material canónico no existe: %', p_keep;
  end if;

  if p_categoria is not null then
    v_cat := public.panol_cat_id(p_categoria);
    if v_cat is null then
      raise exception 'Categoría no encontrada: %', p_categoria;
    end if;
  end if;

  update public.panol_materiales k
  set
    descripcion = coalesce(nullif(p_nombre, ''), k.descripcion),
    categoria_id = coalesce(v_cat, k.categoria_id),
    codigo = coalesce(k.codigo, v_drop.codigo),
    proveedor_id = coalesce(k.proveedor_id, v_drop.proveedor_id),
    proveedor = coalesce(k.proveedor, v_drop.proveedor),
    unidad_medida = coalesce(k.unidad_medida, v_drop.unidad_medida),
    precio_unitario = coalesce(k.precio_unitario, v_drop.precio_unitario),
    moneda = coalesce(k.moneda, v_drop.moneda),
    imagen_url = coalesce(k.imagen_url, v_drop.imagen_url),
    activo = true
  where k.id = p_keep;

  if to_regclass('public.panol_material_modelo') is not null then
    delete from public.panol_material_modelo d
    where d.material_id = p_drop
      and exists (
        select 1
        from public.panol_material_modelo k
        where k.material_id = p_keep
          and k.modelo is not distinct from d.modelo
          and k.variante is not distinct from d.variante
      );

    update public.panol_material_modelo
    set material_id = p_keep
    where material_id = p_drop;
  end if;

  if to_regclass('public.panol_precios') is not null then
    update public.panol_precios set material_id = p_keep where material_id = p_drop;
  end if;

  if to_regclass('public.panol_comprobante_items') is not null then
    update public.panol_comprobante_items set material_id = p_keep where material_id = p_drop;
  end if;

  if to_regclass('public.panol_material_imagenes') is not null then
    update public.panol_material_imagenes set material_id = p_keep where material_id = p_drop;
  end if;

  if to_regclass('public.panol_material_proveedores') is not null then
    delete from public.panol_material_proveedores d
    where d.material_id = p_drop
      and exists (
        select 1 from public.panol_material_proveedores k
        where k.material_id = p_keep
          and k.proveedor_id is not distinct from d.proveedor_id
      );

    update public.panol_material_proveedores set material_id = p_keep where material_id = p_drop;
  end if;

  if to_regclass('public.panol_material_categorias') is not null then
    delete from public.panol_material_categorias d
    where d.material_id = p_drop
      and exists (
        select 1 from public.panol_material_categorias k
        where k.material_id = p_keep
          and k.categoria_id is not distinct from d.categoria_id
      );

    update public.panol_material_categorias set material_id = p_keep where material_id = p_drop;
  end if;

  if to_regclass('public.panol_material_condicion') is not null then
    delete from public.panol_material_condicion d
    where d.material_id = p_drop
      and exists (select 1 from public.panol_material_condicion k where k.material_id = p_keep);

    update public.panol_material_condicion set material_id = p_keep where material_id = p_drop;
  end if;

  delete from public.panol_materiales where id = p_drop;
end;
$function$;
