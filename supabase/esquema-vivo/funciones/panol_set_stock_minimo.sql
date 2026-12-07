CREATE OR REPLACE FUNCTION public.panol_set_stock_minimo(p_material_id uuid, p_stock_minimo numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_profile public.profiles%rowtype;
  v_material public.panol_materiales%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Sesión no válida';
  end if;

  select *
  into v_profile
  from public.profiles
  where id = auth.uid();

  if v_profile.id is null or not (
    coalesce(v_profile.is_admin, false)
    or coalesce(v_profile.role in ('admin', 'tecnica', 'compras', 'panol'), false)
  ) then
    raise exception 'No tenés permisos para cambiar el stock mínimo';
  end if;

  if p_stock_minimo is not null and p_stock_minimo < 0 then
    raise exception 'El stock mínimo no puede ser negativo';
  end if;

  update public.panol_materiales
  set stock_minimo = p_stock_minimo
  where id = p_material_id
  returning * into v_material;

  if not found then
    raise exception 'Material no encontrado';
  end if;

  return jsonb_build_object(
    'id', v_material.id,
    'stock_minimo', v_material.stock_minimo
  );
end;
$function$;
