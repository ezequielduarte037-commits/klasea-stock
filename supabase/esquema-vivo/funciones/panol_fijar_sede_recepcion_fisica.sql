CREATE OR REPLACE FUNCTION public.panol_fijar_sede_recepcion_fisica()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sede text;
  v_snapshot_id uuid;
begin
  if new.estado not in ('recibido', 'parcial') then return new; end if;

  select e.sede into v_sede
    from public.panol_envios e where e.id = new.envio_id;
  if v_sede not in ('Pampa', 'Chubut') then
    raise exception 'El aviso no tiene una sede física válida';
  end if;
  if not public.can_receive_envio(v_sede, auth.uid()) then
    raise exception 'Tu cuenta no puede recibir productos en %', v_sede;
  end if;

  v_snapshot_id := new.obra_snapshot_item_id;
  if v_snapshot_id is null then return new; end if;

  update public.panol_obra_materiales_snapshot
     set stock_sede = v_sede,
         updated_at = now()
   where id = v_snapshot_id
     and stock_sede is distinct from v_sede
     and not public.panol_snapshot_ocupado_en_otra_sede(id, v_sede, new.id);
  return new;
end;
$function$;
