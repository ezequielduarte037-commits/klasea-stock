CREATE OR REPLACE FUNCTION public.torneria_propagar_material_a_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.material_id is null
     or new.plantilla_item_id is null
     or new.material_id is not distinct from old.material_id then
    return new;
  end if;

  -- La plantilla aprende el vinculo: lo heredan las obras futuras.
  update public.torneria_plantilla_items
     set material_id = new.material_id,
         updated_at = now()
   where id = new.plantilla_item_id
     and material_id is distinct from new.material_id;

  -- Y las obras que ya existen pero todavia NO tienen vinculo. Solo se completa
  -- lo que esta vacio: si alguien eligio otro material a proposito en su obra,
  -- no se le pisa.
  update public.torneria_items
     set material_id = new.material_id,
         updated_at = now()
   where plantilla_item_id = new.plantilla_item_id
     and id <> new.id
     and material_id is null
     and activo;

  return new;
end;
$function$;
