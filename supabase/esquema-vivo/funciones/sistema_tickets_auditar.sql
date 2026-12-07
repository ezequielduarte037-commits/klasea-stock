CREATE OR REPLACE FUNCTION public.sistema_tickets_auditar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  new.updated_at := now();

  if tg_op = 'UPDATE' and new.estado is distinct from old.estado then
    -- La fecha de cierre acompaña al estado: si vuelve a abrirse, se limpia.
    if new.estado in ('hecho', 'descartado') then
      new.cerrado_at := coalesce(new.cerrado_at, now());
    else
      new.cerrado_at := null;
    end if;

    insert into public.sistema_ticket_seguimiento (ticket_id, tipo, autor_id, estado_de, estado_a)
    values (new.id, 'estado', auth.uid(), old.estado, new.estado);
  end if;

  return new;
end;
$function$;
