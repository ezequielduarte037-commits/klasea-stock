CREATE OR REPLACE FUNCTION public.panol_borrar_material_seguro(p_material_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_borrado boolean;
begin
  if auth.uid() is null and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'No autenticado';
  end if;
  if p_material_id is null then raise exception 'Falta el material'; end if;
  perform 1 from public.panol_materiales where id = p_material_id for update;
  if not found then return false; end if;
  delete from public.panol_material_modelo where material_id = p_material_id;
  delete from public.panol_materiales where id = p_material_id;
  v_borrado := found;
  if not v_borrado then
    raise exception 'Sin permiso para borrar el material';
  end if;
  return true;
end;
$function$;
