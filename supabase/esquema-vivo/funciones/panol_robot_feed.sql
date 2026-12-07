CREATE OR REPLACE FUNCTION public.panol_robot_feed(p_id uuid, p_token text, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare v_sede text; v_total integer; v_urgent integer; v_notices jsonb; v_offset integer;
begin
  if p_token is null or length(p_token) <> 64 then
    raise exception 'Robot no autorizado' using errcode='42501';
  end if;
  -- Revalidar tambien el permiso de la cuenta que lo vinculo.
  select r.sede into v_sede from public.panol_robots r
    where r.id=p_id and r.revoked_at is null
      and r.token_hash=sha256(convert_to(p_token,'UTF8'))
      and public.can_receive_envio(r.sede,r.created_by);
  if v_sede is null then raise exception 'Robot no autorizado' using errcode='42501'; end if;
  select count(*)::integer, count(*) filter(where prioridad='urgente')::integer
    into v_total,v_urgent from public.panol_envios
    where sede=v_sede and estado in ('enviado','en_preparacion','parcial');
  v_offset := greatest(0,least(coalesce(p_offset,0),greatest(0,v_total-1)));
  select coalesce(jsonb_agg(n.payload order by n.is_urgent desc,n.created_at desc,n.id), '[]'::jsonb)
    into v_notices from (
      select e.id,e.created_at,(e.prioridad='urgente') as is_urgent,
        jsonb_build_object('id',e.id,'title',left(e.titulo,120),'sede',e.sede,
          'urgent',e.prioridad='urgente','items',coalesce(i.pending,0),
          'obra',left(coalesce(nullif(i.obras,''),o.codigo,e.destino,'Sin obra indicada'),100),
          'detail',left(coalesce(i.detail,''),180)) as payload
      from public.panol_envios e
      left join public.produccion_obras o on o.id=e.obra_id
      left join lateral (
        select count(*)::integer as pending,
          string_agg(distinct io.codigo,' / ' order by io.codigo) as obras,
          string_agg(ei.descripcion,' / ' order by ei.id) as detail
        from public.panol_envio_items ei
        left join public.panol_obra_materiales_snapshot s on s.id=ei.obra_snapshot_item_id
        left join public.produccion_obras io on io.id=s.obra_id
        where ei.envio_id=e.id and ei.estado <> 'recibido'
      ) i on true
      where e.sede=v_sede and e.estado in ('enviado','en_preparacion','parcial')
      order by (e.prioridad='urgente') desc,e.created_at desc,e.id
      limit 20 offset v_offset
    ) n;
  return jsonb_build_object('type','feed','status','ok','sede',v_sede,'total',v_total,
    'urgent',v_urgent,'notices',v_notices,'offset',v_offset,'updated',now());
end;
$function$;
