CREATE OR REPLACE FUNCTION public.calendario_decidir_union(p_evento_id uuid, p_objetivo_id uuid, p_unir boolean, p_observacion text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_grupo_id uuid;
  v_evento_titulo text;
  v_objetivo_titulo text;
begin
  if v_uid is null or not exists (
    select 1 from public.profiles p
    where p.id = v_uid
      and (coalesce(p.is_admin, false) or p.role::text in ('admin', 'compras'))
  ) then
    raise exception 'Solo Compras o Administracion pueden decidir una union de transportes';
  end if;

  if p_evento_id is null or p_objetivo_id is null or p_evento_id = p_objetivo_id then
    raise exception 'Seleccion de movimientos invalida';
  end if;

  select coalesce(viaje_grupo_id, id), coalesce(carga, titulo)
  into v_grupo_id, v_objetivo_titulo
  from public.calendario_eventos
  where id = p_objetivo_id
    and clase = 'solicitud_logistica'
    and estado not in ('realizado', 'cancelado')
  for update;

  select coalesce(carga, titulo)
  into v_evento_titulo
  from public.calendario_eventos
  where id = p_evento_id
    and clase = 'solicitud_logistica'
    and estado not in ('realizado', 'cancelado')
  for update;

  if v_grupo_id is null or v_evento_titulo is null then
    raise exception 'No se encontraron ambos movimientos activos';
  end if;

  if p_unir then
    update public.calendario_eventos
    set viaje_grupo_id = v_grupo_id,
        union_estado = 'aceptada',
        union_decidido_por = v_uid,
        union_decidido_at = now(),
        union_observacion = 'Comparte viaje con ' || v_evento_titulo,
        updated_by = v_uid
    where id = p_objetivo_id;

    update public.calendario_eventos
    set viaje_grupo_id = v_grupo_id,
        viaje_sugerido_id = p_objetivo_id,
        union_estado = 'aceptada',
        union_decidido_por = v_uid,
        union_decidido_at = now(),
        union_observacion = 'Comparte viaje con ' || v_objetivo_titulo,
        updated_by = v_uid
    where id = p_evento_id;
  else
    update public.calendario_eventos
    set viaje_sugerido_id = p_objetivo_id,
        union_estado = 'rechazada',
        union_decidido_por = v_uid,
        union_decidido_at = now(),
        union_observacion = coalesce(nullif(trim(p_observacion), ''), 'Se requiere otro transporte por capacidad o recorrido.'),
        updated_by = v_uid
    where id = p_evento_id;
  end if;
end;
$function$;
