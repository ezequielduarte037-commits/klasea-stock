CREATE OR REPLACE FUNCTION public.panol_guard_purchase_item_estado_recepcion()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  -- La RPC de creación intentaba marcar en_panol apenas generaba el aviso.
  -- Si ninguno de sus renglones fue recibido total o parcialmente, conserva
  -- el estado anterior del item de compra.
  if new.status = 'en_panol'
     and old.status is distinct from 'en_panol'
     and exists (
       select 1
         from public.panol_envio_items item
        where item.purchase_request_item_id = new.id
     )
     and not exists (
       select 1
         from public.panol_envio_items item
        where item.purchase_request_item_id = new.id
          and item.estado in ('recibido', 'parcial')
     ) then
    new.status := old.status;
  end if;
  return new;
end;
$function$;
