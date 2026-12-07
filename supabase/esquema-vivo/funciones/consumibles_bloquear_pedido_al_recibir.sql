CREATE OR REPLACE FUNCTION public.consumibles_bloquear_pedido_al_recibir()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  perform p.id
    from public.consumibles_pedidos p
    join public.consumibles_pedido_items i on i.pedido_id = p.id
   where i.id = new.pedido_item_id
   for share of p;
  return new;
end;
$function$;
