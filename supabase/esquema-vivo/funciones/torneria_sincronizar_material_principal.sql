CREATE OR REPLACE FUNCTION public.torneria_sincronizar_material_principal()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item uuid := coalesce(new.item_id, old.item_id);
begin
  update public.torneria_items i
     set material_id = (
       select m.material_id
         from public.torneria_item_materiales m
        where m.item_id = v_item
        order by m.orden, m.created_at
        limit 1
     )
   where i.id = v_item;
  return null;
end;
$function$;
