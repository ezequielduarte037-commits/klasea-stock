CREATE OR REPLACE FUNCTION public.equipos_reserva_coherente()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.estado = 'en_galpon'
     and (new.obra_id is not null or coalesce(trim(new.obra_codigo), '') <> '') then
    new.estado := 'asignado';
  end if;
  return new;
end;
$function$;
