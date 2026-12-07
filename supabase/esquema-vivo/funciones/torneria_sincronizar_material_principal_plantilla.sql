CREATE OR REPLACE FUNCTION public.torneria_sincronizar_material_principal_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item uuid := coalesce(new.plantilla_item_id, old.plantilla_item_id);
begin
  update public.torneria_plantilla_items p
     set material_id = (
       select m.material_id
         from public.torneria_plantilla_item_materiales m
        where m.plantilla_item_id = v_item
        order by m.orden, m.created_at
        limit 1
     )
   where p.id = v_item;
  return null;
end;
$function$;
