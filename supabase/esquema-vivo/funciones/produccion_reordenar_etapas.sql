CREATE OR REPLACE FUNCTION public.produccion_reordenar_etapas(p_linea_id uuid, p_proceso_ids uuid[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_total_linea integer;
  v_total_recibido integer;
  v_base_temporal integer;
begin
  if auth.uid() is null or not public.is_produccion_editor(auth.uid()) then
    raise exception 'No tenés permiso para reordenar esta línea';
  end if;
  if p_linea_id is null then
    raise exception 'Falta la línea de producción';
  end if;
  if p_proceso_ids is null or coalesce(array_length(p_proceso_ids, 1), 0) = 0 then
    raise exception 'La línea no tiene etapas para ordenar';
  end if;

  select count(*)
    into v_total_linea
    from public.linea_procesos lp
   where lp.linea_id = p_linea_id;

  select count(distinct ids.id)
    into v_total_recibido
    from unnest(p_proceso_ids) as ids(id);

  if v_total_recibido <> array_length(p_proceso_ids, 1) then
    raise exception 'La lista contiene etapas repetidas';
  end if;
  if v_total_recibido <> v_total_linea then
    raise exception 'El orden debe incluir las % etapas de la línea', v_total_linea;
  end if;
  if exists (
    select 1
      from unnest(p_proceso_ids) as ids(id)
      left join public.linea_procesos lp
        on lp.id = ids.id
       and lp.linea_id = p_linea_id
     where lp.id is null
  ) then
    raise exception 'Hay una etapa que no pertenece a la línea seleccionada';
  end if;

  select coalesce(max(lp.orden), 0) + v_total_linea + 1000
    into v_base_temporal
    from public.linea_procesos lp
   where lp.linea_id = p_linea_id;

  update public.linea_procesos lp
     set orden = v_base_temporal + desired.pos::integer
    from unnest(p_proceso_ids) with ordinality as desired(id, pos)
   where lp.id = desired.id
     and lp.linea_id = p_linea_id;

  update public.linea_procesos lp
     set orden = desired.pos::integer
    from unnest(p_proceso_ids) with ordinality as desired(id, pos)
   where lp.id = desired.id
     and lp.linea_id = p_linea_id;

  return v_total_recibido;
end;
$function$;
