CREATE OR REPLACE FUNCTION public.panol_conteo_registrar(p_item_id uuid, p_contado numeric, p_teorico numeric, p_libre numeric, p_nota text DEFAULT NULL::text)
 RETURNS panol_conteo_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_item public.panol_conteo_items;
  v_sede text;
  v_tol numeric;
  v_dif numeric;
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_snap uuid;
  v_delicado text;
  v_cubre boolean;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.can_registrar_conteo_fisico(v_uid) then raise exception 'Sin permiso para contar stock'; end if;
  if p_contado is null or p_contado < 0 then raise exception 'Carga cuantos hay (0 si no hay ninguno)'; end if;
  if p_teorico is null then raise exception 'Falta el stock del sistema'; end if;

  select * into v_item from public.panol_conteo_items where id = p_item_id for update;
  if v_item.id is null then raise exception 'Renglon de conteo inexistente'; end if;
  select sede into v_sede from public.panol_conteo_lotes where id = v_item.lote_id;
  v_tol := public.panol_conteo_tolerancia(p_teorico);
  v_delicado := public.panol_conteo_delicado(v_item.material_id, p_teorico);

  if v_item.estado = 'pendiente' then
    v_dif := p_contado - p_teorico;
    -- Un faltante que el stock libre no cubre (el resto está reservado para
    -- obras) nunca se ajusta solo.
    v_cubre := v_dif > 0 or coalesce(p_libre, 0) + v_dif >= -0.0001;
    update public.panol_conteo_items set
      contado = p_contado, contado_por = v_uid, contado_at = now(), teorico = p_teorico,
      nota = coalesce(v_nota, nota), updated_at = now()
    where id = v_item.id returning * into v_item;

    if abs(v_dif) < 0.0001 then
      update public.panol_conteo_items set estado = 'ok' where id = v_item.id returning * into v_item;
    elsif v_delicado is null and abs(v_dif) <= v_tol and v_cubre then
      v_snap := public.panol_conteo_escribir_ajuste(v_item, v_sede, v_dif, 'Conteo diario ' || to_char(now(), 'DD/MM'));
      update public.panol_conteo_items set estado = 'ajustado', ajuste = v_dif, ajuste_snapshot_id = v_snap
      where id = v_item.id returning * into v_item;
    else
      update public.panol_conteo_items set
        estado = 'recontar',
        recuento_motivo = case
          when abs(v_dif) > v_tol then 'grande'
          when v_delicado is not null then v_delicado
          else 'reservado'
        end
      where id = v_item.id returning * into v_item;
    end if;
    return v_item;
  end if;

  if v_item.estado = 'recontar' then
    if v_item.contado_por = v_uid then raise exception 'El segundo conteo lo tiene que hacer otra persona'; end if;
    update public.panol_conteo_items set
      recontado = p_contado, recontado_por = v_uid, recontado_at = now(), teorico = p_teorico,
      nota = coalesce(v_nota, nota), updated_at = now()
    where id = v_item.id returning * into v_item;
    v_dif := p_contado - p_teorico;

    if abs(v_dif) < 0.0001 then
      update public.panol_conteo_items set estado = 'ok' where id = v_item.id returning * into v_item;
    elsif (
        case when v_delicado is null
          then abs(p_contado - v_item.contado) <= public.panol_conteo_tolerancia(p_contado)
          else abs(p_contado - v_item.contado) < 0.0001
        end
      )
      and (v_dif > 0 or coalesce(p_libre, 0) + v_dif >= -0.0001) then
      v_snap := public.panol_conteo_escribir_ajuste(v_item, v_sede, v_dif, 'Conteo diario confirmado por segundo conteo ' || to_char(now(), 'DD/MM'));
      update public.panol_conteo_items set estado = 'ajustado', ajuste = v_dif, ajuste_snapshot_id = v_snap
      where id = v_item.id returning * into v_item;
    else
      update public.panol_conteo_items set estado = 'revisar' where id = v_item.id returning * into v_item;
    end if;
    return v_item;
  end if;

  raise exception 'Este renglon ya se conto';
end;
$function$;
