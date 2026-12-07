CREATE OR REPLACE FUNCTION public.revision_responder(p_item uuid, p_respuesta text, p_valor jsonb DEFAULT NULL::jsonb, p_nota text DEFAULT NULL::text)
 RETURNS revision_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item public.revision_items;
  v_fila jsonb;
  v_deshacer jsonb := null;
  v_cantidad numeric;
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_rev uuid;
begin
  select * into v_item from public.revision_items where id = p_item for update;
  if not found then raise exception 'La revisión ya no existe.'; end if;
  if not public.revision_es_dueno(v_item.modelo) then
    raise exception 'Sólo los dueños de la línea K% pueden responder esta revisión.', v_item.modelo;
  end if;
  if v_nota is not null and length(v_nota) > 1000 then raise exception 'La nota es demasiado larga.'; end if;
  if p_respuesta = 'definido' then raise exception 'Guardá esta respuesta desde su formulario.'; end if;

  perform public.revision_aplicar_deshacer(v_item);
  select to_jsonb(mm) into v_fila from public.panol_material_modelo mm
  where mm.material_id = v_item.material_id and mm.modelo = v_item.modelo and mm.variante = 'standard';

  if v_item.tipo in ('matriz', 'sin_uso') then
    if p_respuesta in ('ok', 'va') then
      null;
    elsif p_respuesta = 'cantidad' then
      v_cantidad := nullif(p_valor->>'cantidad', '')::numeric;
      if v_cantidad is null or v_cantidad <= 0 then raise exception 'Indicá cuánto lleva cada barco.'; end if;
      if v_fila is null then raise exception 'El material ya no está en la matriz K%.', v_item.modelo; end if;
      update public.panol_material_modelo set cantidad = v_cantidad
      where material_id = v_item.material_id and modelo = v_item.modelo and variante = 'standard';
      v_deshacer := jsonb_build_object('fila', v_fila);
    elsif p_respuesta = 'no_va' then
      delete from public.panol_material_modelo where material_id = v_item.material_id and modelo = v_item.modelo and variante = 'standard';
      v_deshacer := jsonb_build_object('fila', v_fila);
    elsif p_respuesta = 'otro' then
      if v_nota is null then raise exception 'Contá qué está mal.'; end if;
    else raise exception 'Respuesta inválida.'; end if;

  elsif v_item.tipo = 'falta' then
    if p_respuesta = 'agregar' then
      v_cantidad := nullif(p_valor->>'cantidad', '')::numeric;
      if v_cantidad is null or v_cantidad <= 0 then raise exception 'Indicá cuánto lleva cada barco.'; end if;
      insert into public.panol_material_modelo(material_id, modelo, variante, cantidad)
      values (v_item.material_id, v_item.modelo, 'standard', v_cantidad)
      on conflict (material_id, modelo, variante) do update set cantidad = excluded.cantidad;
      v_deshacer := jsonb_build_object('fila', v_fila);
    elsif p_respuesta <> 'no_agregar' then raise exception 'Respuesta inválida.'; end if;

  elsif v_item.tipo in ('condicionante_existente', 'semana', 'etapa') then
    if p_respuesta = 'corregir' then
      if v_nota is null then raise exception 'Contá qué hay que corregir.'; end if;
    elsif p_respuesta <> 'ok' then raise exception 'Respuesta inválida.'; end if;

  elsif v_item.tipo = 'condicionante_abierto' then
    if p_respuesta = 'completo' then
      -- "Ya están todos": las preguntas que quedan se cierran solas.
      for v_rev in
        update public.revision_items set respuesta = 'cerrado', valor = jsonb_build_object('por', v_item.id),
          respondido_por = auth.uid(), respondido_at = now()
        where modelo = v_item.modelo and tipo = 'condicionante_abierto' and respuesta is null and id <> v_item.id
        returning revision_id
      loop
        perform public.revision_actualizar_avance(v_rev);
      end loop;
      v_deshacer := jsonb_build_object('cerro', true);
    elsif p_respuesta <> 'ninguno' then raise exception 'Respuesta inválida.'; end if;

  elsif v_item.tipo = 'condicionante_nuevo' then
    if p_respuesta <> 'no_aplica' then raise exception 'Respuesta inválida.'; end if;

  else
    raise exception 'Esta pregunta se responde desde su formulario.';
  end if;

  update public.revision_items set respuesta = p_respuesta, valor = p_valor, nota = v_nota,
    respondido_por = auth.uid(), respondido_at = now(), deshacer = v_deshacer
  where id = p_item returning * into v_item;
  perform public.revision_actualizar_avance(v_item.revision_id);
  return v_item;
end;
$function$;
