CREATE OR REPLACE FUNCTION public.rrhh_empleados_registrar_fecha_baja()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.activo is false and (tg_op = 'INSERT' or old.activo is distinct from false) then
    new.fecha_baja := coalesce(new.fecha_baja, now());
  elsif tg_op = 'UPDATE' and old.activo is false and new.activo is distinct from false then
    new.fecha_baja := null;
  end if;
  return new;
end;
$function$;
