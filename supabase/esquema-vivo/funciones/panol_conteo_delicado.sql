CREATE OR REPLACE FUNCTION public.panol_conteo_delicado(p_material_id uuid, p_teorico numeric)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case
    when exists (
      select 1 from public.panol_materiales m
      where m.id = p_material_id
        and coalesce(m.precio_unitario, 0) > 0
        and (
          (upper(coalesce(m.moneda, '')) = 'USD' and m.precio_unitario >= 100)
          or (upper(coalesce(m.moneda, '')) <> 'USD' and m.precio_unitario >= 150000)
        )
    ) then 'caro'
    when coalesce(p_teorico, 0) <= 10 then 'pocas'
    else null
  end;
$function$;
