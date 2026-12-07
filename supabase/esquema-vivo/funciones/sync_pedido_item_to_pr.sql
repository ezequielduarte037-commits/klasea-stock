CREATE OR REPLACE FUNCTION public.sync_pedido_item_to_pr()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_pr_item_id uuid;
  v_pr_id uuid;
  v_total int;
  v_recibidos int;
begin
  if new.purchase_request_item_id is null then
    return new;
  end if;
  if (tg_op = 'UPDATE' and old.nota_recepcion is not distinct from new.nota_recepcion) then
    return new;
  end if;
  if new.nota_recepcion is null then
    update public.purchase_request_items
       set status = 'pendiente'
     where id = new.purchase_request_item_id
       and status = 'recibido';
    return new;
  end if;

  v_pr_item_id := new.purchase_request_item_id;

  update public.purchase_request_items
     set status = 'recibido'
   where id = v_pr_item_id
   returning request_id into v_pr_id;

  if v_pr_id is null then
    return new;
  end if;

  select count(*),
         count(*) filter (where status in ('recibido','cancelado'))
    into v_total, v_recibidos
    from public.purchase_request_items
   where request_id = v_pr_id;

  if v_total > 0 and v_total = v_recibidos then
    update public.purchase_requests
       set status = 'recibido',
           delivered_at = coalesce(delivered_at, now())
     where id = v_pr_id
       and status not in ('recibido','cancelado');
  end if;

  return new;
end;
$function$;
