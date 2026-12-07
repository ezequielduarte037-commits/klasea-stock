CREATE OR REPLACE FUNCTION public.torneria_materiales_requeridos(p_item_id uuid)
 RETURNS TABLE(material_id uuid, cantidad numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select m.material_id,
         case when count(*) over () = 1 then i.cantidad else m.cantidad end
    from public.torneria_items i
    join public.torneria_item_materiales m on m.item_id = i.id
   where i.id = p_item_id
  union all
  select i.material_id, i.cantidad from public.torneria_items i
   where i.id = p_item_id and i.material_id is not null
     and not exists (select 1 from public.torneria_item_materiales m where m.item_id = i.id);
$function$;
