CREATE OR REPLACE FUNCTION public.notificaciones_panol_avisos_encolar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_users uuid[]; v_actor uuid; v_categoria text; v_title text; v_url text; v_tag text;
begin
  if tg_table_name='panol_envios' then
    if new.estado not in ('enviado','en_preparacion') then return new; end if;
    if tg_op='UPDATE' and old.estado <> 'borrador' then return new; end if;
    select array_agg(p.id) into v_users from public.profiles p where coalesce((to_jsonb(p)->>'activo')::boolean,true) and p.role::text='panol'
      and (p.sede is null or btrim(p.sede)='' or lower(p.sede)='ambas' or p.sede=new.sede);
    v_categoria := 'panol'; v_title := 'Recepción pendiente en '||new.sede;
    v_url := '/recepcion-panol?tab=recepcion&envio='||new.id; v_tag := 'recepcion:'||new.id;
  else
    if new.estado not in ('nuevo','visto','en_proceso') then return new; end if;
    if tg_op='UPDATE' and (new.prioridad is not distinct from old.prioridad or new.prioridad <> 'urgente') then return new; end if;
    select array_agg(p.id) into v_users from public.profiles p where coalesce((to_jsonb(p)->>'activo')::boolean,true)
      and (p.role::text='compras' or (new.prioridad='urgente' and (p.is_admin or p.role::text='admin')));
    v_categoria := 'compras'; v_title := 'Aviso a Compras';
    v_url := '/compras?tab=avisos&aviso='||new.id; v_tag := 'aviso:'||new.id;
  end if;
  v_actor := case when tg_op='INSERT' then coalesce(auth.uid(),new.created_by) else auth.uid() end;
  perform public.notificaciones_push_encolar(coalesce(v_users,'{}'::uuid[]),v_actor,v_categoria,
    v_tag||':'||clock_timestamp(),jsonb_build_object('title',v_title,'body',left(new.titulo,240),
      'url',v_url,'tag',v_tag,'clave',v_tag,'fecha',coalesce(new.updated_at,new.created_at),
      'urgency',case when new.prioridad='urgente' then 'high' else 'normal' end));
  return new;
end;
$function$;
