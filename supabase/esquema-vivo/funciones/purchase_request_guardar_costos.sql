CREATE OR REPLACE FUNCTION public.purchase_request_guardar_costos(p_request_id uuid, p_items jsonb, p_actual_amount numeric DEFAULT NULL::numeric, p_confirmar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_request public.purchase_requests%rowtype;
  v_count integer;
  v_total numeric;
begin
  if current_user not in ('postgres','service_role','supabase_admin') and not exists(
    select 1 from public.profiles where id=auth.uid() and (is_admin or role in ('admin','compras'))
  ) then raise exception 'Sólo Compras puede modificar los precios.' using errcode='42501'; end if;

  select * into v_request from public.purchase_requests where id=p_request_id for update;
  if not found then raise exception 'El pedido no existe o no tenés acceso.' using errcode='42501'; end if;
  perform id from public.purchase_request_items where request_id=p_request_id order by id for update;
  if p_items is null or jsonb_typeof(p_items)<>'array' then
    raise exception 'Falta el detalle de precios por ítem.' using errcode='23514'; end if;
  select count(*) into v_count from public.purchase_request_items where request_id=p_request_id and status<>'cancelado';
  if jsonb_array_length(p_items)<>v_count then
    raise exception 'Cambió la lista de ítems. Volvé a abrir la confirmación y revisá los precios.' using errcode='23514'; end if;

  if v_count>0 then
    if exists(select 1 from jsonb_array_elements(p_items) x where jsonb_typeof(x)<>'object'
      or coalesce(jsonb_typeof(x->'actual_amount'),'null')<>'number') then
      raise exception 'Cargá el importe real de cada ítem antes de confirmar la compra.' using errcode='23514'; end if;
    if (select count(distinct x.id) from jsonb_to_recordset(p_items) x(id uuid,actual_amount numeric))<>v_count
      or exists(select 1 from jsonb_to_recordset(p_items) x(id uuid,actual_amount numeric)
        where x.id is null or round(x.actual_amount,2)<=0 or x.actual_amount>='Infinity'::numeric
          or not exists(select 1 from public.purchase_request_items i where i.id=x.id and i.request_id=p_request_id and i.status<>'cancelado')) then
      raise exception 'Revisá los ítems y sus importes: cada uno debe tener un precio mayor a cero.' using errcode='23514'; end if;
    update public.purchase_request_items i set actual_amount=round(x.actual_amount,2)
    from jsonb_to_recordset(p_items) x(id uuid,actual_amount numeric)
    where i.id=x.id and i.request_id=p_request_id;
    select sum(actual_amount) into v_total from public.purchase_request_items where request_id=p_request_id and status<>'cancelado';
  else
    v_total:=round(p_actual_amount,2);
    if v_total is null or not (v_total>0 and v_total<'Infinity'::numeric) then
      raise exception 'Cargá un importe real mayor a cero para la compra sin ítems.' using errcode='23514'; end if;
  end if;
  update public.purchase_requests set actual_amount=v_total,
    itemized_costs=(v_count>0 or v_request.itemized_costs),
    status=case when p_confirmar then 'comprado' else status end
  where id=p_request_id returning * into v_request;
  return jsonb_build_object('request',to_jsonb(v_request),'items',(
    select coalesce(jsonb_agg(to_jsonb(i) order by i.created_at,i.id),'[]'::jsonb)
    from public.purchase_request_items i where i.request_id=p_request_id));
end;
$function$;
