CREATE OR REPLACE FUNCTION public.set_recibido_timestamp()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.estado = 'recibido' and new.recibido_en is null then
    new.recibido_en := now();
  end if;
  return new;
end;
$function$;
