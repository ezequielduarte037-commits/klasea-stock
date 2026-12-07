CREATE OR REPLACE FUNCTION public.panol_resolver_producto_propuesto(p_ids uuid[], p_material_id uuid, p_ficha jsonb, p_categoria_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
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
$function$;
