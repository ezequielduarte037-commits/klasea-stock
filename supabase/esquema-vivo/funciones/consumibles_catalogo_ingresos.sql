CREATE OR REPLACE FUNCTION public.consumibles_catalogo_ingresos()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with materiales as materialized (
    select id, codigo, codigo_barra, descripcion, alias, unidad_medida,
           categoria_id, ubicacion, proveedor
      from public.panol_materiales
     where es_consumible is true and activo is distinct from false
  )
  select jsonb_build_object(
    'materiales', coalesce((
      select jsonb_agg(jsonb_strip_nulls(to_jsonb(m)) order by descripcion, id)
        from materiales m
    ), '[]'::jsonb),
    'categorias', coalesce((
      select jsonb_agg(jsonb_strip_nulls(to_jsonb(c)))
        from (select id, nombre, parent_id from public.panol_categorias) c
    ), '[]'::jsonb),
    'configuraciones', coalesce((
      select jsonb_agg(jsonb_strip_nulls(to_jsonb(c))) from (
        select c.material_id, c.forma_entrega, c.unidad_entrega,
               c.costo_unitario_ars, c.factor_compra, c.unidad_compra,
               c.proveedor_codigo, c.codigo_etiqueta, c.activo_mostrador
          from public.consumibles_config c
          join materiales m on m.id = c.material_id
      ) c
    ), '[]'::jsonb),
    'codigos', coalesce((
      select jsonb_agg(jsonb_build_object('material_id', b.material_id, 'codigo', b.codigo)
                       order by b.material_id, b.codigo)
        from public.panol_material_codigos_barra b
        join materiales m on m.id = b.material_id
       where b.activo is true
    ), '[]'::jsonb)
  );
$function$;
