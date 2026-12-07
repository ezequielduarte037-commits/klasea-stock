CREATE OR REPLACE FUNCTION public.panol_normalizar_material_detallado_por_linea(p_material_id uuid, p_descripcion text, p_alias text, p_modelo text, p_decision text, p_cantidad numeric, p_evidencia_obra_id uuid, p_evidencia_movimiento_id uuid, p_codigo text, p_codigo_barra text, p_unidad_medida text, p_categoria_id uuid, p_notas text, p_proveedores jsonb, p_cantidad_verificada boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_result jsonb;
  v_supplier jsonb;
  v_supplier_id uuid;
begin
  v_result := public.panol_normalizar_material_detallado_por_linea_base(
    p_material_id, p_descripcion, p_alias, p_modelo, p_decision, p_cantidad,
    p_evidencia_obra_id, p_evidencia_movimiento_id, p_codigo, p_codigo_barra,
    p_unidad_medida, p_categoria_id, p_notas, p_proveedores, p_cantidad_verificada
  );

  for v_supplier in select value from jsonb_array_elements(coalesce(p_proveedores, '[]'::jsonb))
  loop
    begin
      v_supplier_id := nullif(v_supplier ->> 'proveedor_id', '')::uuid;
    exception when invalid_text_representation then
      continue;
    end;
    update public.panol_material_proveedores
       set denominacion_proveedor = nullif(btrim(coalesce(v_supplier ->> 'denominacion_proveedor', '')), ''),
           codigo_proveedor = nullif(btrim(coalesce(v_supplier ->> 'codigo_proveedor', '')), ''),
           componentes_pedido = case
             when jsonb_typeof(v_supplier -> 'componentes_pedido') = 'array' then v_supplier -> 'componentes_pedido'
             else '[]'::jsonb
           end,
           updated_at = now()
     where material_id = p_material_id and proveedor_id = v_supplier_id;
  end loop;
  return v_result;
end;
$function$;
