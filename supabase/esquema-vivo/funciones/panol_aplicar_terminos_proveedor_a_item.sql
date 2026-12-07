CREATE OR REPLACE FUNCTION public.panol_aplicar_terminos_proveedor_a_item()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_request_supplier text;
  v_supplier_id uuid;
  v_supplier_name text;
  v_terms public.panol_material_proveedores%rowtype;
begin
  if new.material_id is null then return new; end if;

  select proveedor into v_request_supplier
    from public.purchase_requests where id = new.request_id;

  if nullif(btrim(coalesce(v_request_supplier, '')), '') is not null then
    select id, nombre into v_supplier_id, v_supplier_name
      from public.panol_proveedores
     where lower(btrim(nombre)) = lower(btrim(v_request_supplier))
     order by activo desc nulls last, created_at desc
     limit 1;
  end if;

  if v_supplier_id is null then
    select m.proveedor_id, p.nombre into v_supplier_id, v_supplier_name
      from public.panol_materiales m
      left join public.panol_proveedores p on p.id = m.proveedor_id
     where m.id = new.material_id;
  end if;

  if v_supplier_id is null then return new; end if;

  select * into v_terms
    from public.panol_material_proveedores
   where material_id = new.material_id and proveedor_id = v_supplier_id;

  new.supplier_id := v_supplier_id;
  new.supplier_name := coalesce(v_supplier_name, v_request_supplier);
  if found then
    new.supplier_description := nullif(btrim(coalesce(v_terms.denominacion_proveedor, '')), '');
    new.supplier_code := nullif(btrim(coalesce(v_terms.codigo_proveedor, '')), '');
    new.supplier_components := coalesce(v_terms.componentes_pedido, '[]'::jsonb);
  end if;
  return new;
end;
$function$;
