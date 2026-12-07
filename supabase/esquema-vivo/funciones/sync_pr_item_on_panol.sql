CREATE OR REPLACE FUNCTION public.sync_pr_item_on_panol()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_request_id uuid;
  v_next_status text;
begin
  if new.purchase_request_item_id is not null
     and new.estado is distinct from old.estado then

    select request_id into v_request_id
    from public.purchase_request_items
    where id = new.purchase_request_item_id;

    if v_request_id is null then return new; end if;

    v_next_status := case
      when new.estado = 'recibido' then 'recibido'
      else 'en_panol'
    end;

    update public.purchase_request_items
       set status = v_next_status,
           updated_at = now()
     where id = new.purchase_request_item_id
       and status <> 'cancelado'
       and status is distinct from v_next_status;

    perform public.sync_purchase_request_status_from_items(v_request_id);
  end if;

  return new;
end;
$function$;
