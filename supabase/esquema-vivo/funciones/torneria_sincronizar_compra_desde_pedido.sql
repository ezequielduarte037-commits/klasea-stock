CREATE OR REPLACE FUNCTION public.torneria_sincronizar_compra_desde_pedido()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_estado text;
begin
  if new.status is not distinct from old.status then
    return new;
  end if;

  v_estado := case new.status
    when 'nuevo' then 'solicitado'
    when 'en_revision' then 'solicitado'
    when 'cotizando' then 'solicitado'
    when 'comprado' then 'comprado'
    when 'recibido' then 'recibido_astillero'
    else null
  end;

  if v_estado is null then
    return new;
  end if;

  update public.torneria_items
     set compra_estado = v_estado,
         updated_at = now()
   where purchase_request_id = new.id
     and purchase_request_item_id is null
     and compra_estado <> 'no_aplica'
     and not no_lleva
     and compra_estado is distinct from v_estado;

  return new;
end;
$function$;
