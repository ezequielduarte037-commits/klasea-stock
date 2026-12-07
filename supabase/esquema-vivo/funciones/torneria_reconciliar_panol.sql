CREATE OR REPLACE FUNCTION public.torneria_reconciliar_panol(p_obra_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item record;
  v_material record;
  v_stock record;
  v_falta numeric;
  v_tomar numeric;
  v_disponible numeric;
  v_completo boolean;
  v_fecha timestamptz;
  v_asignados uuid[];
  v_guard text := coalesce(current_setting('klasea.torneria_panol_sync', true), '');
begin
  if p_obra_id is null or v_guard = 'on' then return; end if;
  -- No esperar con filas del ledger bloqueadas por otra recepción de la obra.
  if not pg_try_advisory_xact_lock(hashtextextended('torneria-panol:' || p_obra_id, 0)) then
    raise exception 'La obra está actualizando sus recepciones. Reintentá.' using errcode = '40001';
  end if;
  perform set_config('klasea.torneria_panol_sync', 'on', true);
  select coalesce(array_agg(distinct r.item_id), '{}'::uuid[]) into v_asignados
    from public.torneria_recepciones_panol r join public.torneria_items i on i.id = r.item_id
    join public.torneria_procesos p on p.id = i.proceso_id where p.obra_id = p_obra_id;

  -- Se revisa lo aún disponible; las salidas físicas quedan como evidencia.
  delete from public.torneria_recepciones_panol r using public.torneria_items i, public.torneria_procesos p
   where r.item_id = i.id and i.proceso_id = p.id and p.obra_id = p_obra_id
     and r.cantidad_egresada = 0;

  for v_item in
    select i.*, p.estado as proceso_estado from public.torneria_items i
    join public.torneria_procesos p on p.id = i.proceso_id
    where p.obra_id = p_obra_id
      and (i.compra_estado_sin_panol is not null or (
        p.estado in ('activo', 'borrador', 'pausado') and i.activo and not i.no_lleva
        and not i.es_resultado and i.compra_estado not in ('no_aplica', 'recibido_astillero')
        and (i.purchase_request_id is null or i.id = any(v_asignados))
        and not exists (
          select 1 from public.torneria_operacion_items oi
          join public.torneria_movimiento_items mi on mi.operacion_item_id = oi.id
          join public.torneria_movimientos mv on mv.id = mi.movimiento_id
          where oi.item_id = i.id and mv.tipo = 'salida'
        )))
    order by i.created_at, i.orden, i.id
  loop
    v_completo := false;
    if v_item.proceso_estado in ('activo', 'borrador', 'pausado')
       and v_item.activo and not v_item.no_lleva and not v_item.es_resultado
       and v_item.compra_estado <> 'no_aplica' then
      v_completo := exists (select 1 from public.torneria_materiales_requeridos(v_item.id));
      for v_material in select * from public.torneria_materiales_requeridos(v_item.id) loop
        select greatest(v_material.cantidad - coalesce(sum(r.cantidad), 0), 0) into v_falta
          from public.torneria_recepciones_panol r
         where r.item_id = v_item.id and r.material_id = v_material.material_id;
        -- Los egresos antiguos pueden estar en filas negativas separadas.
        -- Respetar el saldo neto evita reconocer existencias que ya se retiraron.
        select greatest(coalesce(sum(public.torneria_stock_recibido(s)), 0) - coalesce((
          select sum(r.cantidad - r.cantidad_egresada) from public.torneria_recepciones_panol r
          join public.panol_obra_materiales_snapshot original on original.id = r.snapshot_id
          where original.obra_id = p_obra_id and r.material_id = v_material.material_id), 0), 0)
          into v_disponible
          from public.panol_obra_materiales_snapshot s
         where s.obra_id = p_obra_id and s.material_id = v_material.material_id;
        for v_stock in
          select s.id, public.torneria_stock_recibido(s) - coalesce((
              select sum(r.cantidad - r.cantidad_egresada)
              from public.torneria_recepciones_panol r where r.snapshot_id = s.id), 0) as disponible,
            coalesce(s.recepcion_updated_at, s.created_at) as recibido_at
          from public.panol_obra_materiales_snapshot s
          join public.panol_materiales m on m.id = s.material_id
          where s.obra_id = p_obra_id and s.material_id = v_material.material_id
            and not coalesce(m.es_requisito, false)
            -- No tomar compras reservadas por el circuito anterior.
            and not exists (
              select 1 from public.torneria_items otro
              where otro.id <> v_item.id and otro.activo and not otro.no_lleva
                and otro.purchase_request_item_id = s.purchase_request_item_id
            )
          order by s.recepcion_updated_at nulls last, s.created_at, s.id
        loop
          exit when v_falta <= 0;
          v_tomar := least(v_falta, greatest(v_stock.disponible, 0), v_disponible);
          if v_tomar > 0 then
            insert into public.torneria_recepciones_panol(item_id, snapshot_id, material_id, cantidad, recibido_at)
            values (v_item.id, v_stock.id, v_material.material_id, v_tomar, v_stock.recibido_at)
            on conflict (item_id, snapshot_id) do update
              set cantidad = torneria_recepciones_panol.cantidad + excluded.cantidad;
            v_falta := v_falta - v_tomar;
            v_disponible := v_disponible - v_tomar;
          end if;
        end loop;
        v_completo := v_completo and v_falta <= 0;
      end loop;
    end if;

    if v_completo then
      select max(r.recibido_at) into v_fecha from public.torneria_recepciones_panol r where r.item_id = v_item.id;
      update public.torneria_items
         set compra_estado_sin_panol = coalesce(compra_estado_sin_panol, compra_estado),
             compra_estado = 'recibido_astillero', recibido_astillero_at = v_fecha
       where id = v_item.id and (compra_estado <> 'recibido_astillero' or recibido_astillero_at is distinct from v_fecha);
    elsif v_item.compra_estado_sin_panol is not null then
      -- Una corrección/anulación del ingreso no puede dejar una recepción falsa.
      update public.torneria_items
         set compra_estado = case when no_lleva or es_resultado then 'no_aplica' else compra_estado_sin_panol end,
             compra_estado_sin_panol = null, recibido_astillero_at = null
       where id = v_item.id;
    end if;
  end loop;
  perform set_config('klasea.torneria_panol_sync', v_guard, true);
end;
$function$;
