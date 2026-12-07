CREATE OR REPLACE FUNCTION public.purchase_requests_validar_precio_compra()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_validar boolean := false;
  v_count integer;
  v_missing integer;
  v_total numeric;
begin
  if tg_op = 'INSERT' then
    v_validar := new.status = 'comprado' or new.itemized_costs;
  else
    if old.itemized_costs and not new.itemized_costs then
      raise exception 'El total de este pedido se calcula por ítem.' using errcode='23514';
    end if;
    -- Una recepción parcial histórica no es una compra nueva.
    if pg_trigger_depth() > 1 and old.status = 'recibido' and new.status = 'comprado'
      and not old.itemized_costs and new.actual_amount is not distinct from old.actual_amount then
      return new;
    end if;
    v_validar := (new.status = 'comprado' and new.status is distinct from old.status)
      or (new.status in ('comprado','recibido') and new.actual_amount is distinct from old.actual_amount)
      or new.itemized_costs;
  end if;
  if not v_validar then return new; end if;

  select count(*), count(*) filter (where i.actual_amount is null), coalesce(sum(i.actual_amount),0)
  into v_count,v_missing,v_total from public.purchase_request_items i
  where i.request_id=new.id and i.status <> 'cancelado';

  if new.itemized_costs or (new.status='comprado' and v_count>0) then
    if new.status in ('comprado','recibido') and v_missing>0 then
      raise exception 'Cargá el importe real de cada ítem antes de confirmar la compra.' using errcode='23514';
    end if;
    if new.status='comprado' and v_count=0
      and (tg_op='INSERT' or old.status is distinct from new.status) then
      raise exception 'El pedido no tiene ítems activos para comprar.' using errcode='23514';
    end if;
    new.actual_amount := v_total;
    new.itemized_costs := true;
  elsif new.actual_amount is null or not (new.actual_amount>0 and new.actual_amount<'Infinity'::numeric) then
    raise exception 'Cargá un importe real mayor a cero para marcar la compra como Comprado.' using errcode='23514';
  end if;
  return new;
end;
$function$;
