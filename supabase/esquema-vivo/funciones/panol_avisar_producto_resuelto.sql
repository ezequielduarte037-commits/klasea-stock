CREATE OR REPLACE FUNCTION public.panol_avisar_producto_resuelto(p_material uuid, p_sedes text[])
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_evento uuid; v_users uuid[]; v_sedes text[]; v_producto record; v_actor uuid:=auth.uid();
begin
  select id,descripcion,codigo into v_producto from public.panol_materiales where id=p_material;
  if not found then return null; end if;
  select coalesce(array_agg(distinct s order by s),'{}') into v_sedes
    from unnest(coalesce(p_sedes,'{}')) s where nullif(btrim(s),'') is not null;
  select coalesce(array_agg(p.id),'{}') into v_users from public.profiles p
    where p.role::text='panol' and coalesce(p.activo,true) and not coalesce(p.is_demo,false)
      and p.id is distinct from v_actor
      and (nullif(btrim(p.sede),'') is null or lower(btrim(p.sede))='ambas'
        or cardinality(v_sedes)=0 or p.sede=any(v_sedes));
  insert into public.panol_productos_resueltos(material_id,descripcion,codigo,sedes,destinatarios,actor_id)
    values(p_material,v_producto.descripcion,v_producto.codigo,v_sedes,v_users,v_actor) returning id into v_evento;
  perform public.notificaciones_push_encolar(v_users,v_actor,'panol','recepcion:producto-'||v_evento,
    jsonb_build_object('title','Producto confirmado','body',left(concat_ws(' · ',v_producto.descripcion,nullif(array_to_string(v_sedes,', '),'')),240),
      'url','/stock-panol?material='||p_material,'tag','recepcion:producto-'||v_evento,
      'clave','recepcion:producto-'||v_evento,'fecha',(select created_at from public.panol_productos_resueltos where id=v_evento)));
  return v_evento;
end;
$function$;
