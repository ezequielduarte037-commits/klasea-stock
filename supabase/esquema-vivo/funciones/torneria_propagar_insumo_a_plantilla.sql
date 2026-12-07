CREATE OR REPLACE FUNCTION public.torneria_propagar_insumo_a_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.plantilla_item_id is null
     or new.es_insumo is not distinct from old.es_insumo then
    return new;
  end if;

  update public.torneria_plantilla_items
     set es_insumo = new.es_insumo,
         updated_at = now()
   where id = new.plantilla_item_id
     and es_insumo is distinct from new.es_insumo;

  -- Las obras que ya existen se alinean solas. Aca si se pisa el valor de las
  -- otras obras —a diferencia del vinculo al catalogo— porque no hay un caso
  -- razonable donde el mismo material sea insumo en un barco y pieza en otro:
  -- si lo es, es un error de carga y conviene que se vea corregido en todos.
  update public.torneria_items
     set es_insumo = new.es_insumo,
         updated_at = now()
   where plantilla_item_id = new.plantilla_item_id
     and id <> new.id
     and es_insumo is distinct from new.es_insumo
     and activo;

  return new;
end;
$function$;
