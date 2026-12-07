CREATE OR REPLACE FUNCTION public.panol_productos_resueltos_por_revision()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_sedes text[];
begin
  if new.revisado is not true or old.revisado is true or new.es_consumible is true or new.es_requisito is true then return new; end if;
  if not exists(select 1 from public.profiles where id=old.created_by and role::text='panol') then return new; end if;
  select array_agg(distinct coalesce(nullif(s.stock_sede,''),e.sede)) into v_sedes
    from public.panol_obra_materiales_snapshot s left join public.panol_envios e on e.id=s.panol_envio_id
    where s.material_id=new.id;
  perform public.panol_avisar_producto_resuelto(new.id,v_sedes);
  return new;
end;
$function$;
