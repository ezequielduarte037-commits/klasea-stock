CREATE OR REPLACE FUNCTION public.torneria_salida_egresa_panol_anticipado()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_mov record; v_item record; v_r record; v_s public.panol_obra_materiales_snapshot%rowtype;
  v_total numeric; v_objetivo numeric; v_sacar numeric; v_saldo numeric; v_nota text;
  v_guard text := coalesce(current_setting('klasea.torneria_panol_sync', true), '');
begin
  select * into v_mov from public.torneria_movimientos where id = new.movimiento_id;
  if v_mov.tipo <> 'salida' then return new; end if;
  select i.id, i.clave, p.obra_id, oi.cantidad_requerida into v_item
    from public.torneria_operacion_items oi join public.torneria_items i on i.id = oi.item_id
    join public.torneria_procesos p on p.id = i.proceso_id where oi.id = new.operacion_item_id;
  if not exists (select 1 from public.torneria_recepciones_panol r where r.item_id = v_item.id) then return new; end if;
  if not pg_try_advisory_xact_lock(hashtextextended('torneria-panol:' || v_item.obra_id, 0)) then
    raise exception 'La obra está actualizando sus recepciones. Reintentá.' using errcode = '40001';
  end if;
  perform set_config('klasea.torneria_panol_sync', 'on', true);
  select coalesce(sum(mi.cantidad), 0) into v_total from public.torneria_movimiento_items mi
    join public.torneria_movimientos mv on mv.id = mi.movimiento_id
   where mi.operacion_item_id = new.operacion_item_id and mv.tipo = 'salida';
  v_nota := 'Retirado por Tornería · ' || v_item.clave || coalesce(' · remito ' || nullif(v_mov.remito, ''), '');
  for v_r in select * from public.torneria_recepciones_panol where item_id = v_item.id order by recibido_at, snapshot_id for update loop
    v_objetivo := v_r.cantidad * least(v_total / nullif(v_item.cantidad_requerida, 0), 1);
    v_sacar := greatest(v_objetivo - v_r.cantidad_egresada, 0);
    if v_sacar <= 0 then continue; end if;
    select * into v_s from public.panol_obra_materiales_snapshot where id = v_r.snapshot_id for update;
    v_saldo := public.torneria_stock_recibido(v_s);
    if v_saldo < v_sacar then raise exception 'El stock reservado de % cambió. Revisá el ingreso en Pañol.', v_s.descripcion; end if;
    update public.torneria_recepciones_panol set cantidad_egresada = cantidad_egresada + v_sacar
      where item_id = v_r.item_id and snapshot_id = v_r.snapshot_id;
    if v_saldo = v_sacar then
      update public.panol_obra_materiales_snapshot
         set estado = 'egresado', cantidad = v_saldo, cantidad_egresada = cantidad_egresada + v_sacar,
             obra_origen_id = coalesce(obra_origen_id, obra_id), egreso_at = v_mov.fecha,
             egreso_por = auth.uid(), egreso_nota = v_nota, retirado_por = v_mov.responsable, sector_destino = 'Tornería'
       where id = v_s.id;
    else
      update public.panol_obra_materiales_snapshot
         set cantidad = v_saldo - v_sacar,
             recepcion_cantidad_recibida = (v_saldo - v_sacar)::text, updated_at = now()
       where id = v_s.id;
      insert into public.panol_obra_materiales_snapshot(
        obra_id, obra_origen_id, material_id, descripcion, codigo, cantidad, unidad,
        proveedor, rubro, precio_unitario, moneda, source, estado,
        recepcion_estado, stock_sede, cantidad_egresada, egreso_at, egreso_por, egreso_nota, retirado_por, sector_destino)
      values (v_s.obra_id, v_s.obra_id, v_s.material_id, v_s.descripcion, v_s.codigo, v_sacar, v_s.unidad,
        v_s.proveedor, v_s.rubro, v_s.precio_unitario, v_s.moneda,
        'torneria_retiro', 'egresado', 'recibido', v_s.stock_sede, v_sacar, v_mov.fecha, auth.uid(), v_nota, v_mov.responsable, 'Tornería');
    end if;
  end loop;
  perform set_config('klasea.torneria_panol_sync', v_guard, true);
  return new;
end;
$function$;
