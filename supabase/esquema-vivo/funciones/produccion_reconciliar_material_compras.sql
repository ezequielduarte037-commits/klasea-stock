CREATE OR REPLACE FUNCTION public.produccion_reconciliar_material_compras(p_linea_id uuid, p_material_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_etapa record;
  v_cantidad_fuentes integer;
  v_cantidad numeric;
  v_unidad text;
  v_notas text;
  v_proceso_id uuid;
  v_tarea_id uuid;
  v_orden integer;
begin
  if p_linea_id is null or p_material_id is null then
    return;
  end if;

  -- Plantilla de Compras de la línea.
  for v_etapa in
    select lce.id
      from public.linea_compra_etapas lce
     where lce.linea_id = p_linea_id
       and coalesce(lce.activa, true)
  loop
    select
      count(*)::integer,
      coalesce(sum(lpm.cantidad), 0),
      min(nullif(btrim(lpm.unidad), '')),
      string_agg(distinct nullif(btrim(lpm.notas), ''), ' · '),
      (array_agg(lpm.linea_proceso_id order by lpm.orden, lpm.id))[1],
      (array_agg(lpm.linea_proceso_tarea_id order by lpm.orden, lpm.id)
        filter (where lpm.linea_proceso_tarea_id is not null))[1],
      coalesce(min(lpm.orden), 0)
    into
      v_cantidad_fuentes,
      v_cantidad,
      v_unidad,
      v_notas,
      v_proceso_id,
      v_tarea_id,
      v_orden
    from public.linea_proceso_materiales lpm
    join public.linea_compra_etapa_procesos enlace
      on enlace.linea_proceso_id = lpm.linea_proceso_id
     and enlace.compra_etapa_id = v_etapa.id
    where lpm.material_id = p_material_id;

    if v_cantidad_fuentes = 0 then
      delete from public.linea_compra_etapa_materiales
       where compra_etapa_id = v_etapa.id
         and material_id = p_material_id;
    else
      if v_cantidad_fuentes > 1 then
        v_proceso_id := null;
        v_tarea_id := null;
      end if;

      insert into public.linea_compra_etapa_materiales (
        compra_etapa_id,
        material_id,
        cantidad,
        unidad,
        notas,
        linea_proceso_id,
        linea_proceso_tarea_id,
        orden,
        created_by
      )
      values (
        v_etapa.id,
        p_material_id,
        v_cantidad,
        v_unidad,
        v_notas,
        v_proceso_id,
        v_tarea_id,
        v_orden,
        auth.uid()
      )
      on conflict (compra_etapa_id, material_id)
      do update set
        cantidad = excluded.cantidad,
        unidad = excluded.unidad,
        notas = excluded.notas,
        linea_proceso_id = excluded.linea_proceso_id,
        linea_proceso_tarea_id = excluded.linea_proceso_tarea_id,
        orden = excluded.orden
      where (
        linea_compra_etapa_materiales.cantidad,
        linea_compra_etapa_materiales.unidad,
        linea_compra_etapa_materiales.notas,
        linea_compra_etapa_materiales.linea_proceso_id,
        linea_compra_etapa_materiales.linea_proceso_tarea_id,
        linea_compra_etapa_materiales.orden
      ) is distinct from (
        excluded.cantidad,
        excluded.unidad,
        excluded.notas,
        excluded.linea_proceso_id,
        excluded.linea_proceso_tarea_id,
        excluded.orden
      );
    end if;
  end loop;

  -- Etapas todavía editables de las obras de esa línea.
  for v_etapa in
    select oce.id
      from public.obra_compra_etapas oce
      join public.produccion_obras obra
        on obra.id = oce.obra_id
     where obra.linea_id = p_linea_id
       and oce.estado = 'pendiente'
  loop
    select
      count(*)::integer,
      coalesce(sum(lpm.cantidad), 0),
      min(nullif(btrim(lpm.unidad), '')),
      string_agg(distinct nullif(btrim(lpm.notas), ''), ' · '),
      (array_agg(lpm.linea_proceso_id order by lpm.orden, lpm.id))[1],
      (array_agg(lpm.linea_proceso_tarea_id order by lpm.orden, lpm.id)
        filter (where lpm.linea_proceso_tarea_id is not null))[1],
      coalesce(min(lpm.orden), 0)
    into
      v_cantidad_fuentes,
      v_cantidad,
      v_unidad,
      v_notas,
      v_proceso_id,
      v_tarea_id,
      v_orden
    from public.linea_proceso_materiales lpm
    join public.obra_compra_etapa_procesos enlace
      on enlace.linea_proceso_id = lpm.linea_proceso_id
     and enlace.obra_compra_etapa_id = v_etapa.id
    where lpm.material_id = p_material_id;

    if v_cantidad_fuentes = 0 then
      delete from public.obra_compra_etapa_materiales
       where obra_compra_etapa_id = v_etapa.id
         and material_id = p_material_id
         and origen = 'plantilla';
    else
      if v_cantidad_fuentes > 1 then
        v_proceso_id := null;
        v_tarea_id := null;
      end if;

      insert into public.obra_compra_etapa_materiales (
        obra_compra_etapa_id,
        material_id,
        cantidad,
        unidad,
        notas,
        linea_proceso_id,
        linea_proceso_tarea_id,
        orden,
        origen,
        created_by
      )
      values (
        v_etapa.id,
        p_material_id,
        v_cantidad,
        v_unidad,
        v_notas,
        v_proceso_id,
        v_tarea_id,
        v_orden,
        'plantilla',
        auth.uid()
      )
      on conflict (obra_compra_etapa_id, material_id)
      do update set
        cantidad = excluded.cantidad,
        unidad = excluded.unidad,
        notas = excluded.notas,
        linea_proceso_id = excluded.linea_proceso_id,
        linea_proceso_tarea_id = excluded.linea_proceso_tarea_id,
        orden = excluded.orden
      where obra_compra_etapa_materiales.origen = 'plantilla'
        and (
          obra_compra_etapa_materiales.cantidad,
          obra_compra_etapa_materiales.unidad,
          obra_compra_etapa_materiales.notas,
          obra_compra_etapa_materiales.linea_proceso_id,
          obra_compra_etapa_materiales.linea_proceso_tarea_id,
          obra_compra_etapa_materiales.orden
        ) is distinct from (
          excluded.cantidad,
          excluded.unidad,
          excluded.notas,
          excluded.linea_proceso_id,
          excluded.linea_proceso_tarea_id,
          excluded.orden
        );
    end if;
  end loop;
end;
$function$;
