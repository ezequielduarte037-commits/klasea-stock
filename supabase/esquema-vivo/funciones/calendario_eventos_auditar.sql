CREATE OR REPLACE FUNCTION public.calendario_eventos_auditar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_accion text;
begin
  if tg_op = 'INSERT' then
    if new.clase = 'solicitud_logistica' then
      insert into public.calendario_eventos_historial(
        evento_id, accion, estado_nuevo, detalle, actor_id
      ) values (
        new.id, 'solicitud_creada', new.estado,
        jsonb_build_object(
          'fecha_solicitada', new.fecha_solicitada,
          'hora_solicitada', new.hora_solicitada,
          'tipo_transporte', new.tipo_transporte,
          'obra', new.obra
        ),
        coalesce(auth.uid(), new.created_by)
      );
    end if;
    return null;
  end if;

  if new.clase = 'solicitud_logistica' then
    v_accion := case
      when old.estado is distinct from new.estado then
        case new.estado
          when 'fecha_propuesta' then 'fecha_propuesta'
          when 'fecha_aceptada' then 'fecha_aceptada_por_solicitante'
          when 'confirmado' then 'movimiento_confirmado'
          when 'realizado' then 'movimiento_realizado'
          when 'cancelado' then 'movimiento_cancelado'
          else 'estado_actualizado'
        end
      when old.costo is distinct from new.costo
        or old.moneda is distinct from new.moneda
        or old.costo_detalle is distinct from new.costo_detalle then 'costo_actualizado'
      else 'solicitud_editada'
    end;

    insert into public.calendario_eventos_historial(
      evento_id, accion, estado_anterior, estado_nuevo, detalle, actor_id
    ) values (
      new.id, v_accion, old.estado, new.estado,
      jsonb_build_object(
        'fecha_solicitada', new.fecha_solicitada,
        'fecha_propuesta', new.fecha_propuesta,
        'fecha_confirmada', new.fecha_confirmada,
        'proveedor_logistico', new.proveedor_logistico,
        'costo', new.costo,
        'moneda', new.moneda
      ),
      coalesce(auth.uid(), new.updated_by)
    );
  end if;
  return null;
end;
$function$;
