CREATE OR REPLACE FUNCTION public.panol_cierre_refrescar_items(p_cierre_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cierre public.panol_obra_cierres%rowtype;
  v_obra uuid;
  v_uid uuid := auth.uid();
begin
  select * into v_cierre
    from public.panol_obra_cierres
   where id = p_cierre_id
   for update;

  if not found then raise exception 'No se encontro la revision de materiales'; end if;
  if v_cierre.estado = 'conciliada' then raise exception 'La revision ya esta cerrada'; end if;
  if v_uid is not null and not public.panol_cierre_puede_operar(v_uid) then
    raise exception 'Sin permiso para actualizar la revision de materiales';
  end if;

  v_obra := v_cierre.obra_id;

  update public.panol_obra_cierre_items
     set cantidad_reservada = 0
   where cierre_id = p_cierre_id
     and tipo_origen = 'reservado';

  insert into public.panol_obra_cierre_items (
    cierre_id, material_id, descripcion, codigo, unidad, tipo_origen,
    clave_material, cantidad_reservada, sede_sugerida
  )
  select
    p_cierre_id, g.material_id, g.descripcion, g.codigo, g.unidad,
    'reservado', g.clave, g.reservada, g.sede
  from (
    select
      s.material_id::text as clave,
      s.material_id,
      (array_agg(coalesce(nullif(btrim(s.descripcion), ''), '(sin descripcion)')
        order by s.created_at desc))[1] as descripcion,
      (array_agg(nullif(btrim(s.codigo), ''))
        filter (where nullif(btrim(s.codigo), '') is not null))[1] as codigo,
      coalesce(
        (array_agg(nullif(btrim(s.unidad), ''))
          filter (where nullif(btrim(s.unidad), '') is not null))[1],
        'unidad'
      ) as unidad,
      round(sum(public.panol_stock_movimiento_delta(
        s.source, s.estado, s.recepcion_estado, s.cantidad, s.cantidad_egresada
      ))::numeric, 3) as reservada,
      (array_agg(coalesce(s.stock_sede, e.sede))
        filter (where coalesce(s.stock_sede, e.sede) is not null))[1] as sede
    from public.panol_obra_materiales_snapshot s
    join public.panol_materiales m
      on m.id = s.material_id
     and m.es_requisito is distinct from true
    left join public.panol_envios e on e.id = s.panol_envio_id
    where s.obra_id = v_obra
      and not public.panol_cierre_snapshot_anulado(
        s.notas, s.egreso_nota, s.source, s.stock_nota
      )
    group by s.material_id
  ) g
  where g.reservada > 0.0001
  on conflict (cierre_id, tipo_origen, clave_material) do update
    set material_id = excluded.material_id,
        descripcion = excluded.descripcion,
        codigo = coalesce(excluded.codigo, panol_obra_cierre_items.codigo),
        unidad = coalesce(excluded.unidad, panol_obra_cierre_items.unidad),
        cantidad_reservada = excluded.cantidad_reservada,
        sede_sugerida = coalesce(excluded.sede_sugerida, panol_obra_cierre_items.sede_sugerida);

  perform public.panol_cierre_recalcular_item(i.id)
    from public.panol_obra_cierre_items i
   where i.cierre_id = p_cierre_id
     and i.tipo_origen = 'reservado';

  perform public.panol_cierre_recalcular_cabecera(p_cierre_id);
end;
$function$;
