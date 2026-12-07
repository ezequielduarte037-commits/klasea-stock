CREATE OR REPLACE FUNCTION public.sync_laminacion_pedido_to_pr()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_pr_item_id uuid;
  v_pr_id uuid;
  v_total int;
  v_cerrados int;
  v_recibido numeric := coalesce(new.cantidad_recibida, 0);
  v_pedido   numeric := coalesce(new.cantidad, 0);
  v_texto text;
  v_completados text[] := array['entregado','recibido','completado'];
begin
  if new.purchase_request_item_id is null then
    return new;
  end if;

  -- Antes solo miraba `estado`. Una recepción parcial no cambia el estado
  -- (el pedido sigue abierto), y por eso compras nunca se enteraba.
  if tg_op = 'UPDATE'
     and old.estado = new.estado
     and coalesce(old.cantidad_recibida, 0) = v_recibido then
    return new;
  end if;

  v_pr_item_id := new.purchase_request_item_id;
  v_texto := trim(to_char(v_recibido, 'FM999999990.999'))
             || ' de ' || trim(to_char(v_pedido, 'FM999999990.999'));

  if new.estado = any(v_completados) then
    update public.purchase_request_items
       set status = 'recibido',
           received_quantity = case when v_recibido > 0 then v_texto else received_quantity end
     where id = v_pr_item_id
     returning request_id into v_pr_id;

  elsif v_recibido > 0 then
    update public.purchase_request_items
       set status = 'parcial',
           received_quantity = v_texto
     where id = v_pr_item_id
       and status <> 'cancelado'
     returning request_id into v_pr_id;

  elsif new.estado in ('pendiente', 'pedido') then
    update public.purchase_request_items
       set status = 'pendiente',
           received_quantity = null
     where id = v_pr_item_id
       and status in ('recibido', 'parcial')
     returning request_id into v_pr_id;
  else
    return new;
  end if;

  if v_pr_id is null then
    return new;
  end if;

  -- 'parcial' NO cuenta como cerrado: el pedido padre sigue abierto hasta que llegue todo.
  select count(*),
         count(*) filter (where status in ('recibido','cancelado'))
    into v_total, v_cerrados
    from public.purchase_request_items
   where request_id = v_pr_id;

  if v_total > 0 and v_total = v_cerrados then
    update public.purchase_requests
       set status = 'recibido',
           delivered_at = coalesce(delivered_at, now())
     where id = v_pr_id
       and status not in ('recibido','cancelado');
  end if;

  return new;
end;
$function$;
