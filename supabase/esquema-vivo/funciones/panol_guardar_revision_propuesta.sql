CREATE OR REPLACE FUNCTION public.panol_guardar_revision_propuesta()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if old.material_id is null and old.propuesta_ficha is not null and new.material_id is not null
     and not public.panol_puede_confirmar_ficha() then
    raise exception 'La propuesta debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  return new;
end;
$function$;
