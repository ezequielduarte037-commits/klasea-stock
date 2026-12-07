CREATE OR REPLACE FUNCTION public.consumibles_fusionar_interno(p_viejo uuid, p_nuevo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_viejo public.panol_materiales;
  v_nuevo public.panol_materiales;
  v_cv public.consumibles_config;
  v_codigos int := 0;
  v_agregados int := 0;
begin
  if p_viejo is null or p_nuevo is null or p_viejo = p_nuevo then
    raise exception 'Elegí dos productos distintos';
  end if;
  select * into v_viejo from public.panol_materiales where id = p_viejo for update;
  select * into v_nuevo from public.panol_materiales where id = p_nuevo for update;
  if v_viejo.id is null or v_nuevo.id is null then
    raise exception 'No encontré alguno de los dos productos';
  end if;
  if not coalesce(v_viejo.es_consumible, false) or not coalesce(v_nuevo.es_consumible, false) then
    raise exception 'Los dos tienen que ser consumibles';
  end if;
  if v_nuevo.activo = false then
    raise exception '"%" está dado de baja: elegí un producto activo', v_nuevo.descripcion;
  end if;
  -- Ya fusionado (reintento o segunda corrida): no se hace nada.
  if v_viejo.activo = false
     and position(lower(btrim(v_viejo.descripcion)) in lower(coalesce(v_nuevo.alias, ''))) > 0 then
    return jsonb_build_object('ya_fusionado', true, 'viejo', p_viejo, 'nuevo', p_nuevo);
  end if;
  if exists (select 1 from public.consumibles_movimientos where material_id = p_viejo and anulado_at is null) then
    raise exception '"%" ya tiene movimientos: contá su stock en el producto nuevo y anulalos antes de fusionar', v_viejo.descripcion;
  end if;

  select * into v_cv from public.consumibles_config where material_id = p_viejo for update;
  insert into public.consumibles_config (material_id) values (p_nuevo) on conflict (material_id) do nothing;

  -- El viejo suelta su favorito antes de dárselo al nuevo.
  update public.consumibles_config
     set activo_mostrador = false,
         favorito_orden = null,
         codigo_etiqueta = case when codigo_etiqueta like 'BAJA-%' then codigo_etiqueta else 'BAJA-' || codigo_etiqueta end,
         notas = btrim(coalesce(notas || E'\n', '') || 'Fusionado en "' || v_nuevo.descripcion || '"')
   where material_id = p_viejo;

  update public.consumibles_config
     set favorito_orden = coalesce(favorito_orden, v_cv.favorito_orden),
         stock_maximo = coalesce(stock_maximo, v_cv.stock_maximo),
         cupo_diario = coalesce(cupo_diario, v_cv.cupo_diario)
   where material_id = p_nuevo;

  update public.panol_materiales
     set alias = public.consumibles_alias_sumar(public.consumibles_alias_sumar(alias, v_viejo.descripcion, descripcion), v_viejo.alias, descripcion),
         codigo_barra = coalesce(codigo_barra, v_viejo.codigo_barra),
         stock_minimo = coalesce(stock_minimo, v_viejo.stock_minimo),
         ubicacion = coalesce(ubicacion, v_viejo.ubicacion),
         peso_unitario_g = coalesce(peso_unitario_g, v_viejo.peso_unitario_g),
         peso_muestra_piezas = case when peso_unitario_g is null then v_viejo.peso_muestra_piezas else peso_muestra_piezas end,
         peso_calibrado_at = case when peso_unitario_g is null then v_viejo.peso_calibrado_at else peso_calibrado_at end
   where id = p_nuevo
   returning * into v_nuevo;

  -- Códigos de barras: los de la tabla se mudan; el código y el código de
  -- barras sueltos del viejo se agregan a la tabla del nuevo (el lector los
  -- sigue encontrando).
  update public.panol_material_codigos_barra b
     set material_id = p_nuevo, updated_at = now()
   where b.material_id = p_viejo
     and not exists (select 1 from public.panol_material_codigos_barra x where x.material_id = p_nuevo and x.codigo = b.codigo);
  get diagnostics v_codigos = row_count;
  update public.panol_material_codigos_barra set activo = false, updated_at = now() where material_id = p_viejo and activo;

  insert into public.panol_material_codigos_barra (material_id, codigo, etiqueta, activo)
  select p_nuevo, t.c, left('De ' || v_viejo.descripcion, 120), true
    from (select distinct btrim(c) as c from unnest(array[v_viejo.codigo_barra, v_viejo.codigo]) as c) t
   where nullif(t.c, '') is not null
     and t.c is distinct from v_nuevo.codigo_barra
     and t.c is distinct from v_nuevo.codigo
     and not exists (select 1 from public.panol_material_codigos_barra x where x.material_id = p_nuevo and x.codigo = t.c);
  get diagnostics v_agregados = row_count;

  -- Si el viejo estaba en una lista y el nuevo no, el renglón pasa al nuevo.
  update public.consumibles_lista_items li
     set material_id = case when exists (
           select 1 from public.consumibles_lista_items x where x.lista_id = li.lista_id and x.material_id = p_nuevo
         ) then null else p_nuevo end
   where li.material_id = p_viejo;

  update public.panol_materiales set activo = false, codigo_barra = null where id = p_viejo;

  return jsonb_build_object('viejo', p_viejo, 'nuevo', p_nuevo, 'codigos_movidos', v_codigos + v_agregados, 'alias', v_nuevo.alias);
end;
$function$;
