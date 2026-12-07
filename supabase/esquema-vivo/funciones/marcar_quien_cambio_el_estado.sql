CREATE OR REPLACE FUNCTION public.marcar_quien_cambio_el_estado()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if tg_op = 'INSERT' then
    new.status_changed_by := coalesce(new.status_changed_by, auth.uid());
    new.status_changed_at := coalesce(new.status_changed_at, now());
    return new;
  end if;

  -- Solo cuando cambia el estado. Editar el titulo o adjuntar una foto no es
  -- un cambio de estado y no tiene que reaparecer como novedad.
  if new.status is distinct from old.status then
    new.status_changed_by := auth.uid();
    new.status_changed_at := now();
  end if;
  return new;
end
$function$;
