CREATE OR REPLACE FUNCTION public.materiales_crear_adicional_obra(p_obra_id uuid, p_datos jsonb)
 RETURNS panol_obra_addons
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_addon public.panol_obra_addons;
  v_snapshot_id uuid;
  v_cantidad numeric := (p_datos->>'cantidad')::numeric;
  v_rubro text;
begin
  if auth.uid() is null then raise exception 'No hay usuario autenticado.'; end if;
  if nullif(btrim(p_datos->>'descripcion'),'') is null then raise exception 'Falta la descripción del adicional.'; end if;
  if v_cantidad is null or v_cantidad <= 0 or v_cantidad::text in ('NaN','Infinity','-Infinity') then
    raise exception 'Ingresá una cantidad mayor que cero.';
  end if;
  insert into public.panol_obra_addons(
    obra_id,material_id,descripcion,cantidad,proveedor,tipo,observaciones,
    codigo,unidad,categoria_id,proveedor_id,precio_unitario,moneda,imagen_url,links,codigo_barra,variantes
  ) values (
    p_obra_id,nullif(p_datos->>'material_id','')::uuid,btrim(p_datos->>'descripcion'),v_cantidad,
    nullif(p_datos->>'proveedor',''),coalesce(nullif(p_datos->>'tipo',''),'adicional'),nullif(p_datos->>'observaciones',''),
    nullif(p_datos->>'codigo',''),coalesce(nullif(p_datos->>'unidad',''),'unidad'),
    nullif(p_datos->>'categoria_id','')::uuid,nullif(p_datos->>'proveedor_id','')::uuid,
    nullif(p_datos->>'precio_unitario','')::numeric,nullif(p_datos->>'moneda',''),nullif(p_datos->>'imagen_url',''),
    coalesce(p_datos->'links','[]'::jsonb),nullif(p_datos->>'codigo_barra',''),coalesce(p_datos->'variantes','[]'::jsonb)
  ) returning * into v_addon;
  select nombre into v_rubro from public.panol_categorias where id = v_addon.categoria_id;
  insert into public.panol_obra_materiales_snapshot(
    obra_id,material_id,requisito_material_id,descripcion,codigo,cantidad,unidad,proveedor,rubro,
    tipo,tipo_label,precio_unitario,moneda,notas,source,es_adicional,estado,tipo_pedido
  ) values (
    p_obra_id,v_addon.material_id,v_addon.material_id,v_addon.descripcion,v_addon.codigo,v_cantidad,
    v_addon.unidad,v_addon.proveedor,v_rubro,'addon',
    case when v_addon.tipo='opcional' then 'Opcional' else 'Adicional' end,
    v_addon.precio_unitario,v_addon.moneda,v_addon.observaciones,'adicional_obra',true,'pendiente','adicional'
  ) returning id into v_snapshot_id;
  update public.panol_obra_addons set obra_snapshot_id=v_snapshot_id where id=v_addon.id returning * into v_addon;
  return v_addon;
end;
$function$;
