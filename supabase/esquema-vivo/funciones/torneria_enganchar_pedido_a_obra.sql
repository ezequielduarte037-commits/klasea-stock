CREATE OR REPLACE FUNCTION public.torneria_enganchar_pedido_a_obra(p_request_id uuid, p_obra_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_linea record;
  v_snapshot uuid;
  v_enganchados integer := 0;
begin
  if p_request_id is null or p_obra_id is null then
    return 0;
  end if;

  -- De a una y en orden: si el pedido lleva dos líneas del mismo material -pasa
  -- cuando una obra necesita el mismo buje en dos lados- cada una se lleva un
  -- renglón distinto en vez de pisarse las dos sobre el primero.
  for v_linea in
    select id, material_id
      from public.purchase_request_items
     where request_id = p_request_id
       and material_id is not null
     order by created_at, id
  loop
    select s.id
      into v_snapshot
      from public.panol_obra_materiales_snapshot s
     where s.obra_id = p_obra_id
       and s.material_id = v_linea.material_id
       and s.purchase_request_item_id is null
       and s.estado = 'pendiente'
       and coalesce(s.cantidad_egresada, 0) = 0
     order by s.created_at
     limit 1;

    if v_snapshot is not null then
      update public.panol_obra_materiales_snapshot
         set purchase_request_id = p_request_id,
             purchase_request_item_id = v_linea.id,
             estado = 'pedido',
             updated_at = now()
       where id = v_snapshot;
      v_enganchados := v_enganchados + 1;
    end if;
  end loop;

  return v_enganchados;
end;
$function$;
