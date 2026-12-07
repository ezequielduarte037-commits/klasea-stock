CREATE OR REPLACE FUNCTION public.torneria_recalcular_desde_movimiento()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'DELETE' then
    perform public.torneria_recalcular_operacion(old.operacion_id);
    return old;
  end if;
  if tg_op = 'UPDATE'
     and (old.operacion_id is distinct from new.operacion_id or old.tipo is distinct from new.tipo) then
    perform public.torneria_recalcular_operacion(old.operacion_id);
    perform public.torneria_recalcular_operacion(new.operacion_id);
  end if;
  return new;
end;
$function$;
