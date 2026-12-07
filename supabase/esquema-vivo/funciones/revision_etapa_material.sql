CREATE OR REPLACE FUNCTION public.revision_etapa_material(p_etapa uuid, p_material uuid, p_quitar boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_modelo text; v_cantidad numeric; v_unidad text;
begin
  v_modelo := public.revision_etapa_dueno(p_etapa);
  if p_quitar then
    delete from public.linea_proceso_materiales where linea_proceso_id = p_etapa and material_id = p_material;
    return;
  end if;
  select mm.cantidad, m.unidad_medida into v_cantidad, v_unidad
  from public.panol_material_modelo mm join public.panol_materiales m on m.id = mm.material_id
  where mm.material_id = p_material and mm.modelo = v_modelo and mm.variante = 'standard';
  if v_cantidad is null then raise exception 'Ese material no está en la matriz K%.', v_modelo; end if;
  insert into public.linea_proceso_materiales(linea_proceso_id, material_id, cantidad, unidad, orden)
  values (p_etapa, p_material, v_cantidad, v_unidad,
    coalesce((select max(orden) + 1 from public.linea_proceso_materiales where linea_proceso_id = p_etapa), 0))
  on conflict (linea_proceso_id, material_id) do nothing;
end;
$function$;
