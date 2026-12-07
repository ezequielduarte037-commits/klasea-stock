CREATE OR REPLACE FUNCTION public.panol_generar_cierre_obra(p_obra_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_obra public.produccion_obras%rowtype;
  v_abierto uuid;
  v_cierre uuid;
  v_ciclo int;
  v_ultimo public.panol_obra_cierres%rowtype;
begin
  if p_obra_id is null then
    raise exception 'Falta la obra';
  end if;

  select * into v_obra from public.produccion_obras where id = p_obra_id;
  if not found then
    raise exception 'Obra inexistente';
  end if;

  select id into v_abierto
    from public.panol_obra_cierres
   where obra_id = p_obra_id
     and estado in ('pendiente', 'en_revision')
   order by ciclo desc
   limit 1;

  -- Reintento / guardar de nuevo el estado terminada: no duplicar.
  if v_abierto is not null then
    perform public.panol_cierre_refrescar_items(v_abierto);
    if v_obra.estado = 'terminada' then
      update public.panol_obra_cierres
         set fecha_terminacion = coalesce(fecha_terminacion, v_obra.fecha_fin_real, current_date),
             obra_estado_al_generar = v_obra.estado
       where id = v_abierto;
    end if;
    return v_abierto;
  end if;

  -- Solo se abre una revisión nueva cuando la obra está terminada.
  if v_obra.estado is distinct from 'terminada' then
    return null;
  end if;

  select * into v_ultimo
    from public.panol_obra_cierres
   where obra_id = p_obra_id
   order by ciclo desc
   limit 1;

  -- Si el último ciclo ya está conciliado y la obra NUNCA se reabrió después,
  -- sincronizar / re-terminar no debe abrir otro ciclo ni rehacer devoluciones.
  if v_ultimo.id is not null and v_ultimo.estado = 'conciliada' then
    if v_ultimo.obra_reabierta_at is null
       or v_ultimo.obra_reabierta_at <= coalesce(v_ultimo.conciliada_at, v_ultimo.created_at) then
      return v_ultimo.id;
    end if;
  end if;

  select coalesce(max(ciclo), 0) + 1 into v_ciclo
    from public.panol_obra_cierres
   where obra_id = p_obra_id;

  insert into public.panol_obra_cierres (
    obra_id, ciclo, estado, fecha_terminacion, obra_estado_al_generar
  ) values (
    p_obra_id, v_ciclo, 'pendiente',
    coalesce(v_obra.fecha_fin_real, current_date),
    v_obra.estado
  )
  returning id into v_cierre;

  perform public.panol_cierre_refrescar_items(v_cierre);
  perform public.panol_cierre_registrar_evento(
    v_cierre,
    'generado',
    jsonb_build_object('obra_id', p_obra_id, 'ciclo', v_ciclo)
  );
  return v_cierre;
exception
  when unique_violation then
    -- Carrera: otro proceso acaba de crear el abierto.
    select id into v_abierto
      from public.panol_obra_cierres
     where obra_id = p_obra_id
       and estado in ('pendiente', 'en_revision')
     limit 1;
    if v_abierto is not null then
      perform public.panol_cierre_refrescar_items(v_abierto);
      return v_abierto;
    end if;
    raise;
end;
$function$;
