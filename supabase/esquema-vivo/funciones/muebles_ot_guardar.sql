CREATE OR REPLACE FUNCTION public.muebles_ot_guardar(p_lote_id uuid, p_tipo text, p_numero_ot text, p_titulo text, p_notas text, p_items jsonb DEFAULT '[]'::jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_ot_id uuid;
  v_item jsonb;
  v_orden integer := 0;
begin
  if p_tipo not in ('maderas', 'herrajes') then
    raise exception 'Tipo de OT inválido';
  end if;

  insert into public.muebles_ordenes_trabajo (
    lote_id, tipo, numero_ot, titulo, proveedor, notas, creado_por, actualizado_por
  ) values (
    p_lote_id,
    p_tipo,
    nullif(trim(coalesce(p_numero_ot, '')), ''),
    coalesce(nullif(trim(coalesce(p_titulo, '')), ''), case when p_tipo = 'maderas' then 'OT de maderas' else 'OT de kit de herrajes' end),
    'Oberti',
    nullif(trim(coalesce(p_notas, '')), ''),
    auth.uid(),
    auth.uid()
  )
  on conflict (lote_id, tipo) do update set
    numero_ot = excluded.numero_ot,
    titulo = excluded.titulo,
    proveedor = 'Oberti',
    notas = excluded.notas,
    actualizado_por = auth.uid(),
    updated_at = now()
  returning id into v_ot_id;

  delete from public.muebles_orden_trabajo_items
  where orden_trabajo_id = v_ot_id;

  for v_item in select value from jsonb_array_elements(coalesce(p_items, '[]'::jsonb))
  loop
    if nullif(trim(coalesce(v_item ->> 'descripcion', '')), '') is null then
      continue;
    end if;
    insert into public.muebles_orden_trabajo_items (
      orden_trabajo_id,
      material_id,
      obra_snapshot_id,
      descripcion,
      codigo,
      cantidad,
      unidad,
      notas,
      origen,
      orden
    ) values (
      v_ot_id,
      nullif(v_item ->> 'material_id', '')::uuid,
      nullif(v_item ->> 'obra_snapshot_id', '')::uuid,
      trim(v_item ->> 'descripcion'),
      nullif(trim(coalesce(v_item ->> 'codigo', '')), ''),
      case
        when nullif(v_item ->> 'cantidad', '') is null then null
        else (v_item ->> 'cantidad')::numeric
      end,
      coalesce(nullif(trim(coalesce(v_item ->> 'unidad', '')), ''), 'unidad'),
      nullif(trim(coalesce(v_item ->> 'notas', '')), ''),
      case
        when v_item ->> 'origen' in ('matriz_obra', 'matriz_linea', 'manual') then v_item ->> 'origen'
        else 'manual'
      end,
      v_orden
    );
    v_orden := v_orden + 1;
  end loop;

  insert into public.muebles_ordenes_trabajo_historial (
    orden_trabajo_id, lote_id, tipo, accion, detalle, usuario_id
  ) values (
    v_ot_id,
    p_lote_id,
    p_tipo,
    'OT actualizada',
    jsonb_build_object(
      'numero_ot', nullif(trim(coalesce(p_numero_ot, '')), ''),
      'titulo', p_titulo,
      'notas', p_notas,
      'items', coalesce(p_items, '[]'::jsonb)
    ),
    auth.uid()
  );

  return v_ot_id;
end;
$function$;
