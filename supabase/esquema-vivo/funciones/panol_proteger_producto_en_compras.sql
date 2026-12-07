CREATE OR REPLACE FUNCTION public.panol_proteger_producto_en_compras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if exists (
    select 1 from public.purchase_request_items
     where material_id = old.id
       and (catalog_source = 'panol' or catalog_source is null)
  ) then
    raise exception using errcode = '23503',
      message = 'No se puede borrar: el producto está vinculado a compras. Archivalo para conservar las referencias.';
  end if;
  return old;
end;
$function$;
