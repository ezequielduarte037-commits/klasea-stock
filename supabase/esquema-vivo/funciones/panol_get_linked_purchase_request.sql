CREATE OR REPLACE FUNCTION public.panol_get_linked_purchase_request(p_envio uuid)
 RETURNS TABLE(id uuid, title text, status text, received_quantity text, receipt_notes text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_sede text;
  v_request_id uuid;
begin
  select e.sede, e.purchase_request_id
    into v_sede, v_request_id
    from public.panol_envios e
   where e.id = p_envio;

  if v_request_id is null then return; end if;

  if not public.can_see_envio(v_sede, v_uid) then
    raise exception 'Sin permiso';
  end if;

  return query
  select pr.id, pr.title, pr.status, pr.received_quantity, pr.receipt_notes
    from public.purchase_requests pr
   where pr.id = v_request_id;
end;
$function$;
