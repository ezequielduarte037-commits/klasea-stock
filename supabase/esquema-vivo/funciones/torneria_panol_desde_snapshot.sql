CREATE OR REPLACE FUNCTION public.torneria_panol_desde_snapshot()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op <> 'INSERT' then perform public.torneria_reconciliar_panol(old.obra_id); end if;
  if tg_op <> 'DELETE' and (tg_op = 'INSERT' or new.obra_id is distinct from old.obra_id) then
    perform public.torneria_reconciliar_panol(new.obra_id);
  end if;
  return null;
end;
$function$;
