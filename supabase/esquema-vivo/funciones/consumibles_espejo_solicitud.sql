CREATE OR REPLACE FUNCTION public.consumibles_espejo_solicitud()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.retirado_at is not null and old.retirado_at is null then
    insert into public.consumibles_movimientos (
      material_id, sede, tipo, cantidad,
      empleado_id, empleado_nombre, empleado_dni, metodo_firma,
      obra_id, sector, carril, solicitud_id, snapshot_id, origen, nota, created_at
    )
    select
      s.material_id,
      coalesce(s.stock_sede, new.sede_origen),
      'retiro',
      -abs(coalesce(nullif(s.cantidad_egresada, 0), s.cantidad)),
      new.retirado_por_id, new.retirado_por_nombre, new.retirado_por_dni,
      case when new.retirado_metodo in ('nfc', 'manual') then new.retirado_metodo end,
      coalesce(s.obra_id, new.obra_id),
      coalesce(s.sector_destino, new.sector),
      'planificado',
      new.id,
      s.id,
      'solicitud',
      'Solicitud N° ' || new.numero,
      new.retirado_at
    from public.panol_obra_materiales_snapshot s
    where s.panol_solicitud_id = new.id
      and s.source = 'solicitud_consumible_retiro'
      and s.material_id is not null
      and coalesce(s.stock_sede, new.sede_origen) in ('Pampa', 'Chubut')
      and coalesce(nullif(s.cantidad_egresada, 0), s.cantidad, 0) <> 0
      and lower(coalesce(s.notas, '') || ' ' || coalesce(s.egreso_nota, '')) not like '%[anulado]%'
      and not exists (
        select 1 from public.consumibles_movimientos x
         where x.snapshot_id = s.id and x.anulado_at is null
      )
    -- Mismo orden de candados que cualquier otro carrito: evita bloqueos cruzados.
    order by s.material_id;

  elsif old.retirado_at is not null and new.retirado_at is null then
    update public.consumibles_movimientos
       set anulado_at = now(),
           anulado_por = auth.uid(),
           anulado_motivo = 'Retiro de solicitud deshecho'
     where solicitud_id = new.id
       and origen = 'solicitud'
       and anulado_at is null;
  end if;

  return new;
end;
$function$;
