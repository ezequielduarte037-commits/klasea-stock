CREATE OR REPLACE FUNCTION public.panol_conteo_crear_lote(p_sede text, p_fecha date, p_items jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_lote uuid;
  v_item jsonb;
  v_orden integer := 0;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.can_registrar_conteo_fisico(v_uid) then raise exception 'Sin permiso para contar stock'; end if;
  if p_sede not in ('Pampa', 'Chubut') then raise exception 'Sede invalida: %', p_sede; end if;
  if p_fecha is null or p_fecha > current_date + 1 then raise exception 'Fecha invalida'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then raise exception 'La lista esta vacia'; end if;
  if jsonb_array_length(p_items) > 60 then raise exception 'La lista es demasiado larga'; end if;

  select id into v_lote from public.panol_conteo_lotes where sede = p_sede and fecha = p_fecha;
  if v_lote is not null then return v_lote; end if;

  insert into public.panol_conteo_lotes(sede, fecha, creado_por)
  values (p_sede, p_fecha, v_uid)
  on conflict (sede, fecha) do nothing
  returning id into v_lote;
  if v_lote is null then
    -- Otro equipo lo creó en el mismo instante.
    select id into v_lote from public.panol_conteo_lotes where sede = p_sede and fecha = p_fecha;
    return v_lote;
  end if;

  update public.panol_conteo_items i
  set estado = 'pasado', updated_at = now()
  from public.panol_conteo_lotes l
  where l.id = i.lote_id and l.sede = p_sede and l.fecha < p_fecha and i.estado = 'pendiente';

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_orden := v_orden + 1;
    insert into public.panol_conteo_items(lote_id, material_id, orden, clase, motivo, unidad)
    values (
      v_lote,
      (v_item->>'material_id')::uuid,
      v_orden,
      coalesce(nullif(v_item->>'clase', ''), 'C'),
      nullif(btrim(coalesce(v_item->>'motivo', '')), ''),
      nullif(btrim(coalesce(v_item->>'unidad', '')), '')
    )
    on conflict (lote_id, material_id) do nothing;
  end loop;

  return v_lote;
end;
$function$;
