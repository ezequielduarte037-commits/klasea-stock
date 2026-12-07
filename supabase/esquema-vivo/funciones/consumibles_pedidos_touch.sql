CREATE OR REPLACE FUNCTION public.consumibles_pedidos_touch()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  new.updated_at := now();
  if new.estado = 'pedido' and old.estado is distinct from 'pedido' then
    new.pedido_at := coalesce(new.pedido_at, now());
    new.pedido_por := coalesce(new.pedido_por, auth.uid());
  end if;
  if new.estado in ('cerrado', 'anulado') and old.estado is distinct from new.estado then
    new.cerrado_at := now();
  end if;
  return new;
end;
$function$;
