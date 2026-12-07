CREATE OR REPLACE FUNCTION public.torneria_stock_general(p_material_ids uuid[])
 RETURNS TABLE(material_id uuid, sede text, cantidad numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not coalesce(public.is_torneria_viewer(auth.uid()), false) then raise exception 'Sin permiso para consultar Tornería'; end if;
  return query select s.material_id, coalesce(s.stock_sede, e.sede, 'Sin sede'), sum(public.torneria_stock_recibido(s))
    from public.panol_obra_materiales_snapshot s left join public.panol_envios e on e.id = s.panol_envio_id
   where s.obra_id is null and s.material_id = any(p_material_ids)
   group by s.material_id, coalesce(s.stock_sede, e.sede, 'Sin sede')
   having sum(public.torneria_stock_recibido(s)) > 0;
end;
$function$;
