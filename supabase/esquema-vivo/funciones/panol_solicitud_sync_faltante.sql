CREATE OR REPLACE FUNCTION public.panol_solicitud_sync_faltante()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sol record;
  v_stock numeric := 0;
begin
  if tg_op = 'DELETE' then
    update public.panol_faltantes_compras
       set estado = 'descartado',
           motivo = coalesce(motivo, 'El ítem fue eliminado de la solicitud.')
     where solicitud_item_id = old.id
       and estado not in ('resuelto', 'descartado');
    return old;
  end if;

  select *
    into v_sol
    from public.panol_solicitudes
   where id = new.solicitud_id;

  if new.estado = 'faltante' then
    v_stock := greatest(coalesce(new.stock_disponible_al_marcar, 0), 0);
    insert into public.panol_faltantes_compras(
      solicitud_id, solicitud_item_id, material_id, obra_id,
      solicitud_numero, descripcion, codigo, cantidad_solicitada,
      stock_disponible, cantidad_faltante, unidad, obra_texto, sede,
      sector, prioridad, es_consumible, motivo, created_by, updated_by
    )
    values (
      new.solicitud_id, new.id, new.material_id, v_sol.obra_id,
      v_sol.numero, new.descripcion, new.codigo, new.cantidad,
      v_stock, greatest(coalesce(new.cantidad, 0) - v_stock, 0),
      new.unidad, v_sol.obra_texto, v_sol.sede_origen,
      v_sol.sector, v_sol.prioridad, new.es_consumible,
      case
        when new.faltante_auto then 'Stock insuficiente detectado automáticamente.'
        else 'Marcado como faltante por pañol.'
      end,
      coalesce(v_sol.created_by, auth.uid()), auth.uid()
    )
    on conflict (solicitud_item_id) do update set
      solicitud_id = excluded.solicitud_id,
      material_id = excluded.material_id,
      obra_id = excluded.obra_id,
      solicitud_numero = excluded.solicitud_numero,
      descripcion = excluded.descripcion,
      codigo = excluded.codigo,
      cantidad_solicitada = excluded.cantidad_solicitada,
      stock_disponible = excluded.stock_disponible,
      cantidad_faltante = excluded.cantidad_faltante,
      unidad = excluded.unidad,
      obra_texto = excluded.obra_texto,
      sede = excluded.sede,
      sector = excluded.sector,
      prioridad = excluded.prioridad,
      es_consumible = excluded.es_consumible,
      motivo = excluded.motivo,
      estado = case
        when public.panol_faltantes_compras.estado in ('pedido', 'comprado')
          then public.panol_faltantes_compras.estado
        else 'nuevo'
      end,
      resuelto_por = null,
      resuelto_at = null,
      updated_by = auth.uid(),
      updated_at = now();
  else
    update public.panol_faltantes_compras
       set estado = 'resuelto',
           motivo = case
             when motivo is null then 'El ítem dejó de estar marcado como faltante.'
             else motivo
           end
     where solicitud_item_id = new.id
       and estado not in ('resuelto', 'descartado');
  end if;

  return new;
end;
$function$;
