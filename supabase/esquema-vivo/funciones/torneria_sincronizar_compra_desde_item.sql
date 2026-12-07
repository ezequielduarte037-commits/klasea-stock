CREATE OR REPLACE FUNCTION public.torneria_sincronizar_compra_desde_item()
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
    when 'pendiente' then 'solicitado'
    when 'pedido' then 'comprado'
    when 'parcial' then 'comprado'
    when 'en_panol' then 'recibido_astillero'
    when 'recibido' then 'recibido_astillero'
    else null
  end;

  -- 'cancelado' no se mapea: que compras cancele el item no significa que
  -- torneria ya no necesite el material. Queda como estaba y alguien decide.
  if v_estado is null then
    return new;
  end if;

  update public.torneria_items
     set compra_estado = v_estado,
         updated_at = now()
   where purchase_request_item_id = new.id
     and compra_estado <> 'no_aplica'
     and not no_lleva
     and compra_estado is distinct from v_estado;

  return new;
end;
$function$;
