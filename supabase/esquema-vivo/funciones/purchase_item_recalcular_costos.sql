CREATE OR REPLACE FUNCTION public.purchase_item_recalcular_costos()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_ids uuid[];
begin
  if tg_op='INSERT' then v_ids:=array[new.request_id];
  elsif tg_op='DELETE' then v_ids:=array[old.request_id];
  else v_ids:=array[old.request_id,new.request_id]; end if;
  update public.purchase_requests r
  set actual_amount=(select coalesce(sum(i.actual_amount),0) from public.purchase_request_items i
    where i.request_id=r.id and i.status<>'cancelado')
  where r.id=any(v_ids) and r.itemized_costs;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;
