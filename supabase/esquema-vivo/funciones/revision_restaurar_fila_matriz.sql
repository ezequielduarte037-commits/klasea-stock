CREATE OR REPLACE FUNCTION public.revision_restaurar_fila_matriz(p_material uuid, p_modelo text, p_fila jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_fila is null or jsonb_typeof(p_fila) = 'null' then
    delete from public.panol_material_modelo where material_id = p_material and modelo = p_modelo and variante = 'standard';
  else
    insert into public.panol_material_modelo(id, material_id, modelo, cantidad, variante, created_at, producto_predeterminado_id, especificaciones_defecto)
    select r.id, r.material_id, r.modelo, r.cantidad, r.variante, r.created_at, r.producto_predeterminado_id, coalesce(r.especificaciones_defecto, '{}'::jsonb)
    from jsonb_populate_record(null::public.panol_material_modelo, p_fila) r
    on conflict (material_id, modelo, variante) do update
      set cantidad = excluded.cantidad, producto_predeterminado_id = excluded.producto_predeterminado_id,
          especificaciones_defecto = excluded.especificaciones_defecto;
  end if;
end;
$function$;
