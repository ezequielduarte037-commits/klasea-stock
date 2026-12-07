CREATE OR REPLACE FUNCTION public.panol_guard_snapshot_estado_recepcion()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.estado in ('en_panol', 'recibido', 'parcial')
     and lower(coalesce(new.recepcion_estado, 'pendiente')) not in ('recibido', 'parcial') then
    if tg_op = 'INSERT' then
      new.estado := case
        when new.purchase_request_id is not null
          or new.purchase_request_item_id is not null then 'comprado'
        else 'pendiente'
      end;
    elsif old.estado not in ('en_panol', 'recibido', 'parcial', 'egresado') then
      new.estado := old.estado;
    end if;
  end if;
  return new;
end;
$function$;
