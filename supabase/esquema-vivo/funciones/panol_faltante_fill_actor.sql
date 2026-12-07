CREATE OR REPLACE FUNCTION public.panol_faltante_fill_actor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  new.updated_by := coalesce(auth.uid(), new.updated_by, old.updated_by);
  new.updated_at := now();
  if new.estado in ('resuelto', 'descartado') and old.estado is distinct from new.estado then
    new.resuelto_por := auth.uid();
    new.resuelto_at := now();
  elsif new.estado not in ('resuelto', 'descartado') then
    new.resuelto_por := null;
    new.resuelto_at := null;
  end if;
  return new;
end;
$function$;
