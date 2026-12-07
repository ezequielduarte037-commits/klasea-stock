CREATE OR REPLACE FUNCTION public.sync_purchase_request_status_from_items(p_request_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_total int;
  v_open int;
  v_received int;
begin
  if p_request_id is null then return; end if;

  select
    count(*)::int,
    count(*) filter (where status not in ('recibido', 'cancelado'))::int,
    count(*) filter (where status = 'recibido')::int
  into v_total, v_open, v_received
  from public.purchase_request_items
  where request_id = p_request_id;

  if coalesce(v_total, 0) = 0 then return; end if;

  if v_open = 0 and v_received > 0 then
    update public.purchase_requests
       set status = 'recibido',
           delivered_at = coalesce(delivered_at, now()),
           closed_at = coalesce(closed_at, now()),
           received_quantity = coalesce(nullif(received_quantity, ''), v_received::text || case when v_received = 1 then ' item' else ' items' end),
           receipt_notes = coalesce(nullif(receipt_notes, ''), 'Recepcionado por Panol.'),
           updated_at = now()
     where id = p_request_id
       and status not in ('recibido', 'cancelado');
  elsif v_open > 0 then
    update public.purchase_requests
       set status = 'comprado',
           closed_at = null,
           updated_at = now()
     where id = p_request_id
       and status = 'recibido';
  end if;
end;
$function$;
