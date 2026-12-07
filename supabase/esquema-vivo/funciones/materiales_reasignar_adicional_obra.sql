CREATE OR REPLACE FUNCTION public.materiales_reasignar_adicional_obra(p_addon_id uuid, p_obra_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_addon public.panol_obra_addons;
  v_snapshot public.panol_obra_materiales_snapshot;
begin
  if auth.uid() is null then raise exception 'No hay usuario autenticado.'; end if;
  select * into v_addon from public.panol_obra_addons where id=p_addon_id for update;
  if not found or v_addon.obra_snapshot_id is null then raise exception 'No se encontró el adicional. Actualizá la lista.'; end if;
  select * into v_snapshot from public.panol_obra_materiales_snapshot where id=v_addon.obra_snapshot_id for update;
  if not found or v_snapshot.obra_id<>v_addon.obra_id then raise exception 'Revisá la obra del adicional antes de moverlo.'; end if;
  if v_snapshot.estado<>'pendiente' or v_snapshot.purchase_request_id is not null
    or v_snapshot.purchase_request_item_id is not null or v_snapshot.panol_envio_id is not null
    or v_snapshot.panol_envio_item_id is not null or v_snapshot.recepcion_estado is not null or v_snapshot.egreso_at is not null then
    raise exception 'Este adicional ya tiene compras o movimientos. No se puede reasignar desde la lista.';
  end if;
  update public.panol_obra_materiales_snapshot set obra_id=p_obra_id where id=v_snapshot.id;
  if not found then raise exception 'No tenés permiso para mover el adicional.'; end if;
  update public.panol_obra_addons set obra_id=p_obra_id where id=p_addon_id;
  if not found then raise exception 'No tenés permiso para mover el adicional.'; end if;
end;
$function$;
