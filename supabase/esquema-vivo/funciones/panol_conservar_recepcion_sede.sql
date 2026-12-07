CREATE OR REPLACE FUNCTION public.panol_conservar_recepcion_sede()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_sede_nueva text;
begin
  if old.recepcion_estado not in ('recibido', 'parcial') then return new; end if;
  if old.stock_sede is null then return new; end if;
  if new.panol_envio_item_id is not distinct from old.panol_envio_item_id then
    return new;
  end if;
  if new.panol_envio_item_id is null then return new; end if;

  select e.sede into v_sede_nueva
    from public.panol_envio_items i
    join public.panol_envios e on e.id = i.envio_id
   where i.id = new.panol_envio_item_id;

  if v_sede_nueva is not null and v_sede_nueva is distinct from old.stock_sede then
    new.panol_envio_id := old.panol_envio_id;
    new.panol_envio_item_id := old.panol_envio_item_id;
    new.recepcion_estado := old.recepcion_estado;
    new.recepcion_cantidad_recibida := old.recepcion_cantidad_recibida;
    new.recepcion_nota := old.recepcion_nota;
    new.recepcion_updated_at := old.recepcion_updated_at;
    new.stock_sede := old.stock_sede;
    if old.estado = 'egresado' then
      new.estado := old.estado;
    end if;
  end if;
  return new;
end;
$function$;
