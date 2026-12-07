CREATE OR REPLACE FUNCTION public.torneria_aplicar_metadata_operacion_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_origen text;
begin
  if new.plantilla_operacion_id is null then
    return new;
  end if;

  select origen_sugerido
    into v_origen
    from public.torneria_plantilla_operaciones
   where id = new.plantilla_operacion_id;

  new.origen := coalesce(nullif(btrim(v_origen), ''), 'Astillero');
  return new;
end;
$function$;
