CREATE OR REPLACE FUNCTION public.panol_conteo_escribir_ajuste(p_item panol_conteo_items, p_sede text, p_cantidad numeric, p_nota text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_mat record;
  v_id uuid;
  v_qty numeric := abs(p_cantidad);
  v_suma boolean := p_cantidad > 0;
begin
  if v_qty < 0.0001 then return null; end if;
  select descripcion, codigo, unidad_medida, proveedor, precio_unitario, moneda
    into v_mat from public.panol_materiales where id = p_item.material_id;

  insert into public.panol_obra_materiales_snapshot(
    obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor,
    tipo, tipo_label, precio_unitario, moneda, notas, source, estado,
    recepcion_estado, recepcion_updated_at, stock_sede, stock_nota,
    egreso_at, egreso_por, egreso_nota, retirado_por, sector_destino, cantidad_egresada, es_adicional
  ) values (
    null, p_item.material_id, coalesce(v_mat.descripcion, 'Material'), v_mat.codigo, v_qty,
    coalesce(p_item.unidad, v_mat.unidad_medida, 'unidad'), nullif(btrim(coalesce(v_mat.proveedor, '')), ''),
    case when v_suma then 'ajuste_ingreso' else 'egreso_ajuste_conteo' end,
    case when v_suma then 'Ajuste por conteo' else 'Faltante por conteo' end,
    v_mat.precio_unitario, v_mat.moneda, p_nota,
    case when v_suma then 'ajuste_ingreso' else 'egreso_ajuste_conteo' end,
    case when v_suma then 'en_panol' else 'egresado' end,
    case when v_suma then 'recibido' else 'egresado' end,
    now(), p_sede, p_nota,
    case when v_suma then null else now() end,
    case when v_suma then null else v_uid end,
    case when v_suma then null else p_nota end,
    case when v_suma then null else 'conteo diario' end,
    case when v_suma then null else 'Ajuste de conteo' end,
    case when v_suma then 0 else v_qty end,
    false
  ) returning id into v_id;
  return v_id;
end;
$function$;
