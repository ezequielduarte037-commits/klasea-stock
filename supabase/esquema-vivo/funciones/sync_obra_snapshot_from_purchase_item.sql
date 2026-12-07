CREATE OR REPLACE FUNCTION public.sync_obra_snapshot_from_purchase_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.panol_obra_materiales_snapshot s
     set estado = case
           when new.status in ('pedido','en_panol','recibido','cancelado') then new.status
           else s.estado
         end,
         updated_at = now()
   where s.purchase_request_item_id = new.id
     and (
       s.panol_envio_item_id is null
       or new.status in ('en_panol','recibido','cancelado')
     )
     and s.estado <> 'egresado';

  return new;
end;
$function$;
