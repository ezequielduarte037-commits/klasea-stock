CREATE OR REPLACE FUNCTION public.revision_linea_semanas(p_item uuid, p_antes numeric, p_despues numeric)
 RETURNS revision_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_item public.revision_items; v_prev record; v_desde date;
begin
  select * into v_item from public.revision_items where id = p_item for update;
  if not found then raise exception 'La revisión ya no existe.'; end if;
  if v_item.tipo <> 'linea_semanas' then raise exception 'Esta revisión no es la de semanas de producción.'; end if;
  if not public.revision_es_dueno(v_item.modelo) then raise exception 'Sólo los dueños de la línea K% pueden contestarla.', v_item.modelo; end if;
  if p_antes is null or p_antes < 1 or p_antes > 30 then raise exception 'Las semanas de laminado antes del desmolde tienen que estar entre 1 y 30.'; end if;
  if p_despues is null or p_despues < 1 or p_despues > 80 then raise exception 'Las semanas del desmolde a la botadura tienen que estar entre 1 y 80.'; end if;

  perform public.revision_aplicar_deshacer(v_item);
  select semanas_antes_desmolde a, semanas_despues_desmolde d, semanas_produccion_estimadas t into v_prev
  from public.lineas_produccion where nombre = 'K' || v_item.modelo and activa limit 1;
  update public.lineas_produccion set semanas_antes_desmolde = p_antes, semanas_despues_desmolde = p_despues,
    semanas_produccion_estimadas = p_antes + p_despues
  where nombre = 'K' || v_item.modelo and activa;

  update public.revision_items set respuesta = 'definido', valor = jsonb_build_object('antes', p_antes, 'despues', p_despues),
    nota = null, respondido_por = auth.uid(), respondido_at = now(),
    deshacer = jsonb_build_object('linea_antes', v_prev.a, 'linea_despues', v_prev.d, 'linea_total', v_prev.t)
  where id = p_item returning * into v_item;
  perform public.revision_actualizar_avance(v_item.revision_id);

  -- Las semanas del plan arrancan el próximo día hábil.
  select h.dia into v_desde from public.revision_dias_habiles((now() at time zone 'America/Argentina/Buenos_Aires')::date + 1, 1) h;
  perform public.revisiones_armar_semanas(v_item.modelo, greatest(v_desde,
    (select min(dia) + 1 from public.revisiones_tecnicas where modelo = v_item.modelo)));
  return v_item;
end;
$function$;
