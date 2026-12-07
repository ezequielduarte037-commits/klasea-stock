CREATE OR REPLACE FUNCTION public.panol_asignar_obras_remito(p_comprobante_id uuid, p_obra_ids uuid[] DEFAULT ARRAY[]::uuid[])
 RETURNS TABLE(obra_id uuid)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_solicitadas uuid[] := coalesce(p_obra_ids, array[]::uuid[]);
  v_validas uuid[];
  v_cantidad_solicitada integer;
begin
  if not public.puede_operar_scanner_panol(auth.uid()) then
    raise exception 'No tenes permiso para clasificar remitos.' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.panol_comprobantes c
    where c.id = p_comprobante_id
      and c.origen_carga = 'scanner_panol'
  ) then
    raise exception 'El remito no existe o no pertenece al scanner.' using errcode = 'P0002';
  end if;

  select count(distinct solicitadas.id)
  into v_cantidad_solicitada
  from unnest(v_solicitadas) as solicitadas(id);

  select coalesce(array_agg(distinct o.id), array[]::uuid[])
  into v_validas
  from public.produccion_obras o
  where o.id = any(v_solicitadas);

  if cardinality(v_validas) <> v_cantidad_solicitada then
    raise exception 'Una de las obras seleccionadas ya no existe.' using errcode = '23503';
  end if;

  delete from public.panol_comprobante_obras po
  where po.comprobante_id = p_comprobante_id;

  insert into public.panol_comprobante_obras (comprobante_id, obra_id, created_by)
  select p_comprobante_id, seleccionadas.id, auth.uid()
  from unnest(v_validas) as seleccionadas(id)
  on conflict (comprobante_id, obra_id) do nothing;

  update public.panol_comprobantes c
  set obra_id = case when cardinality(v_validas) = 1 then v_validas[1] else null end,
      updated_at = now()
  where c.id = p_comprobante_id;

  return query
  select po.obra_id
  from public.panol_comprobante_obras po
  where po.comprobante_id = p_comprobante_id
  order by po.created_at, po.obra_id;
end;
$function$;
