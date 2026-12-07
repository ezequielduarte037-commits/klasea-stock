CREATE OR REPLACE FUNCTION public.revision_aplicar_deshacer(p_item revision_items)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v jsonb := p_item.deshacer; v_rev uuid;
begin
  if p_item.respuesta is null or v is null then return; end if;
  if v ? 'fila' then
    perform public.revision_restaurar_fila_matriz(p_item.material_id, p_item.modelo, v->'fila');
  end if;
  if v ? 'por_obra' then
    update public.panol_materiales set producto_por_obra = (v->>'por_obra')::boolean where id = p_item.material_id;
  end if;
  if v ? 'condicionante_creado' then
    delete from public.panol_matriz_condicionantes where id = (v->>'condicionante_creado')::uuid;
  end if;
  if v ? 'linea_antes' then
    update public.lineas_produccion set semanas_antes_desmolde = (v->>'linea_antes')::numeric,
      semanas_despues_desmolde = (v->>'linea_despues')::numeric, semanas_produccion_estimadas = (v->>'linea_total')::numeric
    where nombre = 'K' || p_item.modelo and activa;
    if v->>'linea_antes' is null then perform public.revisiones_armar_semanas(p_item.modelo, current_date); end if;
  end if;
  if v ? 'cerro' then
    for v_rev in
      update public.revision_items set respuesta = null, valor = null, respondido_por = null, respondido_at = null
      where modelo = p_item.modelo and tipo = 'condicionante_abierto' and respuesta = 'cerrado' and valor->>'por' = p_item.id::text
      returning revision_id
    loop
      perform public.revision_actualizar_avance(v_rev);
    end loop;
  end if;
  if v ? 'semanas' then
    if v->>'semanas' is null then
      delete from public.fechas_offsets where modelo = '*' and evento_key = 'linea_proceso:' || p_item.linea_proceso_id;
    else
      insert into public.fechas_offsets(evento_key, modelo, semanas, referencia, updated_at)
      values ('linea_proceso:' || p_item.linea_proceso_id, '*', (v->>'semanas')::numeric, 'desmolde', now())
      on conflict (evento_key, modelo) do update set semanas = excluded.semanas, updated_at = now();
    end if;
  end if;
  if v ? 'dias' then
    update public.linea_procesos set dias_estimados = (v->>'dias')::numeric where id = p_item.linea_proceso_id;
  end if;
end;
$function$;
