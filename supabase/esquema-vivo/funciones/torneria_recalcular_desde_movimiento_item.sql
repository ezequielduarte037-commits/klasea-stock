CREATE OR REPLACE FUNCTION public.torneria_recalcular_desde_movimiento_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_old_op uuid;
  v_new_op uuid;
begin
  if tg_op in ('UPDATE', 'DELETE') then
    select m.operacion_id into v_old_op
      from public.torneria_movimientos m
     where m.id = old.movimiento_id;
  end if;
  if tg_op in ('INSERT', 'UPDATE') then
    select m.operacion_id into v_new_op
      from public.torneria_movimientos m
     where m.id = new.movimiento_id;
  end if;
  if v_old_op is not null then perform public.torneria_recalcular_operacion(v_old_op); end if;
  if v_new_op is not null and v_new_op is distinct from v_old_op then
    perform public.torneria_recalcular_operacion(v_new_op);
  end if;
  return coalesce(new, old);
end;
$function$;
