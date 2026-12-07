CREATE OR REPLACE FUNCTION public.torneria_recalcular_desde_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_operacion uuid;
begin
  if old.activo is distinct from new.activo then
    for v_operacion in
      select oi.operacion_id
      from public.torneria_operacion_items oi
      where oi.item_id = new.id
    loop
      perform public.torneria_recalcular_operacion(v_operacion);
    end loop;
  end if;
  return new;
end;
$function$;
