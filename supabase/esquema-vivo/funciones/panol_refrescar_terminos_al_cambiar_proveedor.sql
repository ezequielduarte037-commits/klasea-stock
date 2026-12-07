CREATE OR REPLACE FUNCTION public.panol_refrescar_terminos_al_cambiar_proveedor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.proveedor is distinct from old.proveedor then
    -- Incluir request_id en SET vuelve a ejecutar el snapshot de cada renglón.
    update public.purchase_request_items
       set request_id = request_id
     where request_id = new.id and material_id is not null;
  end if;
  return new;
end;
$function$;
