CREATE OR REPLACE FUNCTION public.revertir_snapshot_al_borrar_pedido_compra()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform set_config('app.audit_origin', 'pedido_eliminado', true);
  perform set_config(
    'app.audit_note',
    'Pedido de compras eliminado: se revierte el estado de planificación.',
    true
  );

  update public.panol_obra_materiales_snapshot snapshot
     set estado = 'pendiente',
         purchase_request_id = null,
         purchase_request_item_id = null,
         updated_at = now()
   where (
       snapshot.purchase_request_id = old.id
       or snapshot.purchase_request_item_id in (
         select item.id
           from public.purchase_request_items item
          where item.request_id = old.id
       )
     )
     and snapshot.estado in ('pedido', 'comprado')
     and snapshot.panol_envio_id is null
     and snapshot.panol_envio_item_id is null
     and snapshot.egreso_at is null;

  return old;
end;
$function$;
