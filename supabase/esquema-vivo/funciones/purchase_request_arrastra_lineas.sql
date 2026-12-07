CREATE OR REPLACE FUNCTION public.purchase_request_arrastra_lineas()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_destino text;
begin
  if new.status is not distinct from old.status then
    return new;
  end if;

  v_destino := case new.status
    when 'comprado' then 'pedido'
    when 'recibido' then 'recibido'
    else null
  end;

  -- 'nuevo', 'en_revision', 'cotizando' y 'cancelado' no arrastran. Cancelar el
  -- pedido no se propaga porque que Compras lo cancele no significa que el área
  -- ya no necesite el material: eso lo decide una persona.
  if v_destino is null then
    return new;
  end if;

  update public.purchase_request_items
     set status = v_destino,
         updated_at = now()
   where request_id = new.id
     and status <> 'cancelado'
     and public.purchase_item_rank(status) is not null
     and public.purchase_item_rank(status) < public.purchase_item_rank(v_destino);

  return new;
end;
$function$;
