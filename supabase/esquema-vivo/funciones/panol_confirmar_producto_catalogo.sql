CREATE OR REPLACE FUNCTION public.panol_confirmar_producto_catalogo(p_material_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_material record;
begin
  if not public.panol_puede_confirmar_ficha() then
    raise exception 'La ficha debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  select * into v_material from public.panol_materiales where id=p_material_id for update;
  if not found or v_material.es_requisito is true or v_material.activo is false then
    raise exception 'No se encontró un producto activo para confirmar.';
  end if;
  if v_material.revisado is true then return false; end if;
  update public.panol_materiales set revisado=true where id=p_material_id;
  return true;
end;
$function$;
