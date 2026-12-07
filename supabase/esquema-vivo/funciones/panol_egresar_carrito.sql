CREATE OR REPLACE FUNCTION public.panol_egresar_carrito(p_items jsonb, p_destino_obra_id uuid DEFAULT NULL::uuid, p_nota text DEFAULT NULL::text, p_retirado_por text DEFAULT NULL::text, p_sector_destino text DEFAULT NULL::text, p_retiro jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item jsonb;
  v_id uuid;
  v_ids jsonb := '[]'::jsonb;
  v_count integer := 0;
begin
  if auth.uid() is null then raise exception 'Usuario no autenticado'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'El carrito esta vacio';
  end if;
  if jsonb_array_length(p_items) > 100 then raise exception 'El carrito supera los 100 renglones'; end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_id := public.panol_egresar_producto(
      nullif(v_item ->> 'material_id', '')::uuid,
      nullif(v_item ->> 'descripcion', ''),
      nullif(v_item ->> 'codigo', ''),
      replace(coalesce(nullif(v_item ->> 'cantidad', ''), '0'), ',', '.')::numeric,
      coalesce(nullif(v_item ->> 'unidad', ''), 'unidad'),
      nullif(v_item ->> 'sede', ''),
      nullif(v_item ->> 'obra_id', '')::uuid,
      p_destino_obra_id,
      p_nota,
      p_retirado_por,
      p_sector_destino,
      coalesce((v_item ->> 'es_adicional')::boolean, false),
      nullif(v_item ->> 'variante', ''),
      nullif(v_item ->> 'producto_material_id', '')::uuid,
      p_retiro
    );
    v_ids := v_ids || jsonb_build_array(v_id);
    v_count := v_count + 1;
  end loop;

  return jsonb_build_object('cantidad', v_count, 'egreso_ids', v_ids);
end;
$function$;
