CREATE OR REPLACE FUNCTION public.consumibles_movimiento_solo_anular()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if old.anulado_at is not null then
    raise exception 'El movimiento ya está anulado';
  end if;
  if (to_jsonb(new) - array['anulado_at', 'anulado_por', 'anulado_motivo'])
     is distinct from (to_jsonb(old) - array['anulado_at', 'anulado_por', 'anulado_motivo']) then
    raise exception 'Un movimiento de consumibles no se edita: anulalo y cargalo de nuevo';
  end if;
  if new.anulado_at is null then
    raise exception 'Solo se puede anular el movimiento';
  end if;
  if old.tipo = 'inventario' and exists (
    select 1
      from public.consumibles_movimientos x
     where x.material_id = old.material_id
       and x.sede = old.sede
       and x.tipo = 'inventario'
       and x.anulado_at is null
       and x.id <> old.id
       and x.created_at >= old.created_at
  ) then
    raise exception 'Hay un conteo posterior de este producto: si este estaba mal, volvé a contar en vez de anularlo';
  end if;
  new.anulado_por := coalesce(auth.uid(), new.anulado_por);
  return new;
end;
$function$;
