CREATE OR REPLACE FUNCTION public.panol_reposicion_avisar(p_obra_id uuid, p_snapshot_id uuid, p_descripcion text, p_cantidad numeric, p_destino text, p_retirado_por text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_obra record;
  v_aviso public.compras_avisos%rowtype;
  v_linea text;
  v_items int;
begin
  select id, codigo, estado into v_obra from public.produccion_obras where id = p_obra_id;
  -- Lo que sale de una obra terminada es sobrante: no hay nada que reponer.
  if not found or v_obra.estado is distinct from 'activa' then return null; end if;

  v_linea := format(
    '· %s × %s → %s%s',
    trim(to_char(coalesce(p_cantidad, 1), 'FM999999990.###')),
    coalesce(nullif(btrim(p_descripcion), ''), 'Material'),
    coalesce(nullif(btrim(p_destino), ''), 'otro destino'),
    case when nullif(btrim(p_retirado_por), '') is null then ''
         else format(' (retiró %s)', btrim(p_retirado_por)) end
  );

  select * into v_aviso
    from public.compras_avisos
   where origen = 'panol_reposicion'
     and project_id = p_obra_id
     and estado = 'nuevo'
     and created_by is not distinct from v_uid
     and created_at > now() - interval '15 minutes'
   order by created_at desc
   limit 1
   for update;

  if found then
    if position(p_snapshot_id::text in coalesce(v_aviso.source_ref, '')) > 0 then
      return v_aviso.id;
    end if;
    v_items := 1 + (
      select count(*) from regexp_split_to_table(coalesce(v_aviso.detalle, ''), E'\n') l
       where l like '· %'
    );
    update public.compras_avisos
       set titulo = format('Reponer en %s: %s ítems', v_obra.codigo, v_items),
           material = null,
           detalle = concat_ws(E'\n', v_aviso.detalle, v_linea),
           source_ref = concat_ws(',', v_aviso.source_ref, p_snapshot_id::text)
     where id = v_aviso.id;
    return v_aviso.id;
  end if;

  insert into public.compras_avisos (
    titulo, detalle, material, project_id, destino, prioridad, origen, source_ref, created_by
  ) values (
    format('Reponer en %s: %s', v_obra.codigo, coalesce(nullif(btrim(p_descripcion), ''), 'material')),
    format('Salió del stock de la %s hacia otro destino. Hay que volver a pedirlo para la %s:', v_obra.codigo, v_obra.codigo)
      || E'\n' || v_linea,
    nullif(btrim(p_descripcion), ''),
    p_obra_id,
    'Obra ' || v_obra.codigo,
    'media',
    'panol_reposicion',
    p_snapshot_id::text,
    v_uid
  )
  returning id into v_aviso.id;
  return v_aviso.id;
end;
$function$;
