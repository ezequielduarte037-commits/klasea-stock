CREATE OR REPLACE FUNCTION public.torneria_panol_desde_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_proceso_id uuid;
begin
  if tg_table_name = 'torneria_item_materiales' then
    select proceso_id into v_proceso_id from public.torneria_items where id = coalesce(new.item_id, old.item_id);
  else v_proceso_id := coalesce(new.proceso_id, old.proceso_id);
  end if;
  perform public.torneria_reconciliar_panol((select obra_id from public.torneria_procesos where id = v_proceso_id));
  return null;
end;
$function$;
