CREATE OR REPLACE FUNCTION public.panol_cierre_conciliar(p_cierre_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cierre public.panol_obra_cierres%rowtype;
  v_abiertos int;
  v_excepciones int;
  v_sin_producto int;
  v_resumen jsonb;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.panol_cierre_puede_operar(v_uid) then
    raise exception 'Sin permiso para cerrar la revision';
  end if;

  select * into v_cierre
    from public.panol_obra_cierres
   where id = p_cierre_id
   for update;
  if not found then raise exception 'No se encontro la revision'; end if;
  if v_cierre.estado = 'conciliada' then return v_cierre.resumen; end if;

  perform public.panol_cierre_refrescar_items(p_cierre_id);

  select count(*) into v_sin_producto
    from public.panol_cierre_requisitos_sin_producto(p_cierre_id);
  if v_sin_producto > 0 then
    raise exception 'Hay % requisito(s) de matriz sin producto fisico identificado.', v_sin_producto;
  end if;

  select
    count(*) filter (
      where i.estado in ('pendiente', 'parcial')
         or coalesce(i.cantidad_pendiente, 0) > 0.0001
    ),
    count(*) filter (
      where i.estado = 'excepcion' or coalesce(i.cantidad_aclaracion, 0) > 0.0001
    )
  into v_abiertos, v_excepciones
  from public.panol_obra_cierre_items i
  join public.panol_materiales m
    on m.id = i.material_id
   and m.es_requisito is distinct from true
  where i.cierre_id = p_cierre_id
    and i.tipo_origen = 'reservado'
    and (
      coalesce(i.cantidad_reservada, 0) > 0.0001
      or coalesce(i.cantidad_recibida, 0) > 0.0001
      or coalesce(i.cantidad_aclaracion, 0) > 0.0001
      or coalesce(i.cantidad_utilizada, 0) > 0.0001
    );

  if v_abiertos > 0 then
    raise exception 'Todavia hay % sobrante(s) sin liberar, egresar o documentar.', v_abiertos;
  end if;
  if v_excepciones > 0 and not public.panol_cierre_puede_excepcion(v_uid) then
    raise exception 'Hay diferencias documentadas. Debe cerrar la revision un usuario autorizado.';
  end if;

  select jsonb_build_object(
    'liberados', coalesce(sum(i.cantidad_recibida), 0),
    'egresados', coalesce(sum(i.cantidad_utilizada), 0),
    'diferencias', coalesce(sum(i.cantidad_aclaracion), 0),
    'items', count(*)
  )
  into v_resumen
  from public.panol_obra_cierre_items i
  join public.panol_materiales m
    on m.id = i.material_id
   and m.es_requisito is distinct from true
  where i.cierre_id = p_cierre_id
    and i.tipo_origen = 'reservado'
    and (
      coalesce(i.cantidad_reservada, 0) > 0.0001
      or coalesce(i.cantidad_recibida, 0) > 0.0001
      or coalesce(i.cantidad_aclaracion, 0) > 0.0001
      or coalesce(i.cantidad_utilizada, 0) > 0.0001
    );

  update public.panol_obra_cierres
     set estado = 'conciliada',
         conciliada_at = now(),
         conciliada_por = v_uid,
         resumen = v_resumen,
         items_pendientes = 0
   where id = p_cierre_id;

  perform public.panol_cierre_registrar_evento(p_cierre_id, 'conciliada', v_resumen);
  return v_resumen;
end;
$function$;
