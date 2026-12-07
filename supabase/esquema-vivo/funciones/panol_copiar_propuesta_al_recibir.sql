CREATE OR REPLACE FUNCTION public.panol_copiar_propuesta_al_recibir()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  update public.panol_obra_materiales_snapshot set propuesta_ficha = new.propuesta_ficha
   where id = new.obra_snapshot_item_id and material_id is null and requisito_material_id is null
     and propuesta_ficha is null;
  return new;
end;
$function$;
