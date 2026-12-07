CREATE OR REPLACE FUNCTION public.consumibles_pedido_items_solo_borrador()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_pedido uuid := coalesce(new.pedido_id, old.pedido_id);
  v_estado text;
begin
  if tg_op = 'UPDATE' and new.pedido_id is distinct from old.pedido_id then
    raise exception 'No se puede mover un renglón a otro pedido';
  end if;

  select estado into v_estado
    from public.consumibles_pedidos
   where id = v_pedido
   for share;

  if v_estado = 'borrador' or (
    v_estado = 'pedido'
    and current_user in ('postgres', 'supabase_admin')
    and current_setting('klasea.corrigiendo_pedido_consumibles', true) = v_pedido::text
  ) then
    return coalesce(new, old);
  end if;
  raise exception 'El pedido ya se confirmó: usá Editar pedido';
end;
$function$;
