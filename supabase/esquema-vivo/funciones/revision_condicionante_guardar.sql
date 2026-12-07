CREATE OR REPLACE FUNCTION public.revision_condicionante_guardar(p_item uuid, p_nombre text, p_tipo text, p_por_defecto boolean, p_items jsonb)
 RETURNS revision_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item public.revision_items;
  v_cond uuid;
  v_n integer;
  v_nombre text := btrim(coalesce(p_nombre, ''));
begin
  select * into v_item from public.revision_items where id = p_item for update;
  if not found then raise exception 'La revisión ya no existe.'; end if;
  if v_item.tipo not in ('condicionante_nuevo', 'condicionante_abierto') then raise exception 'Esta revisión no define un condicionante.'; end if;
  if not public.revision_es_dueno(v_item.modelo) then
    raise exception 'Sólo los dueños de la línea K% pueden definir condicionantes.', v_item.modelo;
  end if;
  if length(v_nombre) < 3 or length(v_nombre) > 120 then raise exception 'Poné un nombre de 3 a 120 letras.'; end if;
  if p_tipo not in ('opcional_estandar','configuracion','motorizacion','equipamiento','otro') then raise exception 'Elegí qué tipo de condicionante es.'; end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Agregá al menos un material que cambie.';
  end if;
  if exists (select 1 from jsonb_array_elements(p_items) x where x->>'tipo_item' not in ('matriz','extra','quita')
      or nullif(x->>'cantidad','')::numeric is null or (x->>'cantidad')::numeric <= 0
      or not exists (select 1 from public.panol_materiales m where m.id = nullif(x->>'material_id','')::uuid)) then
    raise exception 'Cada material necesita producto, acción y cantidad.';
  end if;

  perform public.revision_aplicar_deshacer(v_item);
  if exists (select 1 from public.panol_matriz_condicionantes where modelo = v_item.modelo and lower(nombre) = lower(v_nombre)) then
    raise exception 'La K% ya tiene un condicionante con ese nombre.', v_item.modelo;
  end if;
  insert into public.panol_matriz_condicionantes(modelo, nombre, tipo, activo_por_defecto, activo, orden)
  values (v_item.modelo, v_nombre, p_tipo, coalesce(p_por_defecto, false), true,
    coalesce((select max(orden) + 1 from public.panol_matriz_condicionantes where modelo = v_item.modelo), 1))
  returning id into v_cond;
  insert into public.panol_matriz_condicionante_items(condicionante_id, material_id, descripcion, cantidad, unidad, tipo_item, activo, orden)
  select v_cond, m.id, m.descripcion, (x->>'cantidad')::numeric, coalesce(nullif(x->>'unidad',''), m.unidad_medida, 'unidad'), x->>'tipo_item', true, o::integer
  from jsonb_array_elements(p_items) with ordinality t(x, o) join public.panol_materiales m on m.id = (x->>'material_id')::uuid;
  get diagnostics v_n = row_count;

  update public.revision_items set respuesta = 'definido',
    valor = jsonb_build_object('condicionante_id', v_cond, 'nombre', v_nombre, 'items', v_n, 'tipo', p_tipo),
    nota = null, respondido_por = auth.uid(), respondido_at = now(),
    deshacer = jsonb_build_object('condicionante_creado', v_cond)
  where id = p_item returning * into v_item;
  perform public.revision_actualizar_avance(v_item.revision_id);
  return v_item;
end;
$function$;
