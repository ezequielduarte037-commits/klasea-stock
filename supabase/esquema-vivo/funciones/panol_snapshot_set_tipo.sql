CREATE OR REPLACE FUNCTION public.panol_snapshot_set_tipo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.purchase_request_id is not null then
    select coalesce(pr.tipo_pedido, new.tipo_pedido) into new.tipo_pedido
    from public.purchase_requests pr where pr.id = new.purchase_request_id;
  end if;
  -- Pampa: nada estándar → se toma como stock
  if coalesce(new.stock_sede,'') = 'Pampa' and new.tipo_pedido = 'estandar' then
    new.tipo_pedido := 'stock';
  end if;
  new.es_adicional := (new.tipo_pedido = 'adicional');
  return new;
end $function$;
