CREATE OR REPLACE FUNCTION public.panol_conteo_resolver(p_item_id uuid, p_aplicar boolean, p_cantidad numeric, p_teorico numeric, p_nota text DEFAULT NULL::text)
 RETURNS panol_conteo_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_item public.panol_conteo_items;
  v_sede text;
  v_dif numeric;
  v_snap uuid;
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
begin
  if not public.panol_conteo_puede_resolver(v_uid) then raise exception 'Solo administracion resuelve diferencias'; end if;
  select * into v_item from public.panol_conteo_items where id = p_item_id for update;
  if v_item.id is null then raise exception 'Renglon de conteo inexistente'; end if;
  if v_item.estado not in ('revisar', 'recontar') then raise exception 'Este renglon no esta pendiente de revision'; end if;
  select sede into v_sede from public.panol_conteo_lotes where id = v_item.lote_id;

  if not coalesce(p_aplicar, false) then
    update public.panol_conteo_items set estado = 'descartado', resuelto_por = v_uid, resuelto_at = now(),
      nota = coalesce(v_nota, nota), updated_at = now()
    where id = v_item.id returning * into v_item;
    return v_item;
  end if;

  if p_cantidad is null or p_cantidad < 0 then raise exception 'Cantidad invalida'; end if;
  if p_teorico is null then raise exception 'Falta el stock del sistema'; end if;
  v_dif := p_cantidad - p_teorico;
  v_snap := public.panol_conteo_escribir_ajuste(v_item, v_sede, v_dif, coalesce(v_nota, 'Diferencia de conteo resuelta por administracion'));
  update public.panol_conteo_items set
    estado = case when abs(v_dif) < 0.0001 then 'ok' else 'ajustado' end,
    ajuste = nullif(v_dif, 0), ajuste_snapshot_id = v_snap, teorico = p_teorico,
    resuelto_por = v_uid, resuelto_at = now(), nota = coalesce(v_nota, nota), updated_at = now()
  where id = v_item.id returning * into v_item;
  return v_item;
end;
$function$;
