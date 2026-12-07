CREATE OR REPLACE FUNCTION public.panol_solicitud_proteger_estado_entregado()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.estado = 'entregado' and old.estado <> 'entregado' then
    if new.retirado_at is null or not (
      exists (
        select 1
          from public.panol_obra_materiales_snapshot m
         where m.panol_solicitud_id = new.id
           and m.source in ('egreso_solicitud', 'solicitud_consumible_retiro')
           and lower(coalesce(m.notas, '') || ' ' || coalesce(m.egreso_nota, '')) not like '%[anulado]%'
      )
      or exists (
        select 1
          from public.consumibles_movimientos c
         where c.solicitud_id = new.id
           and c.origen = 'solicitud'
           and c.anulado_at is null
      )
    ) then
      raise exception 'Confirmá el retiro desde la firma para generar los movimientos de stock';
    end if;
  end if;

  if old.estado = 'entregado' and new.estado <> 'entregado' and exists (
    select 1
      from public.panol_obra_materiales_snapshot m
     where m.panol_solicitud_id = new.id
       and m.source in ('egreso_solicitud', 'solicitud_consumible_retiro')
       and lower(coalesce(m.notas, '') || ' ' || coalesce(m.egreso_nota, '')) not like '%[anulado]%'
  ) then
    raise exception 'Deshacé el retiro desde el comprobante para revertir el stock';
  end if;

  return new;
end;
$function$;
