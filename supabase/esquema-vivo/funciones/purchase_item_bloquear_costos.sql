CREATE OR REPLACE FUNCTION public.purchase_item_bloquear_costos()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_ids uuid[];
begin
  if tg_op='INSERT' then v_ids:=array[new.request_id];
  elsif tg_op='DELETE' then v_ids:=array[old.request_id];
  else v_ids:=array[old.request_id,new.request_id]; end if;
  perform id from public.purchase_requests where id=any(v_ids) order by id for update;
  if tg_op<>'DELETE'
    and ((tg_op='INSERT' and new.actual_amount is not null)
      or (tg_op='UPDATE' and new.actual_amount is distinct from old.actual_amount))
    and current_user not in ('postgres','service_role','supabase_admin')
    and not exists(select 1 from public.profiles where id=auth.uid() and (is_admin or role in ('admin','compras'))) then
    raise exception 'Sólo Compras puede modificar los precios.' using errcode='42501';
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$function$;
