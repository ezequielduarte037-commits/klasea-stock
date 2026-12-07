CREATE OR REPLACE FUNCTION public.notificaciones_compras_encolar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_request uuid; v_actor uuid; v_title text; v_body text; v_key text; v_tag text;
  v_pedido public.purchase_requests%rowtype; v_users uuid[]; v_fecha timestamptz; v_contexto text;
  v_extra jsonb := '{}'::jsonb; v_disponible timestamptz := now(); v_agrupar boolean := false; v_ventana bigint;
begin
  if tg_table_name='purchase_requests' then
    v_request := new.id; v_pedido := new;
    if tg_op='INSERT' then
      v_title := case when new.priority='urgente' then 'Nuevo pedido urgente' else 'Nuevo pedido de compra' end;
      v_actor := coalesce(auth.uid(),new.created_by); v_key := 'compra:'||new.id||':alta'; v_fecha := new.created_at;
    elsif new.status is distinct from old.status then
      v_title := case new.status when 'nuevo' then 'Pedido vuelto a la cola' when 'en_revision' then 'Pedido en revisión'
        when 'cotizando' then 'Pedido en cotización' when 'comprado' then 'Pedido comprado'
        when 'recibido' then 'Pedido recibido' when 'cancelado' then 'Pedido cancelado'
        else 'Pedido actualizado' end;
      v_actor := auth.uid();
      v_key := 'compra:'||new.id||':estado:'||clock_timestamp(); v_fecha := coalesce(new.status_changed_at,new.updated_at);
    elsif new.priority is distinct from old.priority and new.priority in ('alta','urgente') then
      v_title := case new.priority when 'urgente' then 'Pedido marcado urgente' else 'Pedido con prioridad alta' end;
      v_actor := auth.uid(); v_key := 'compra:'||new.id||':prioridad:'||clock_timestamp();
    elsif new.assigned_to is distinct from old.assigned_to and new.assigned_to is not null then
      v_title := 'Te asignaron un pedido'; v_actor := auth.uid(); v_key := 'compra:'||new.id||':asignado:'||clock_timestamp();
      v_users := array[new.assigned_to];
    else return new; end if;
    v_tag := 'compra:'||new.id;
  elsif tg_table_name='request_comments' then
    v_request := new.request_id; v_actor := coalesce(auth.uid(),new.author_id);
    select * into v_pedido from public.purchase_requests where id=v_request;
    v_title := 'Mensaje en '||coalesce(v_pedido.title,'un pedido');
    v_body := coalesce((select nullif(btrim(username),'')||': ' from public.profiles where id=new.author_id),'')
      ||left(btrim(regexp_replace(regexp_replace(new.body,'<[^>]+>',' ','g'),'\s+',' ','g')),180);
    v_key := 'comentario:'||new.id; v_tag := 'compra-mensaje:'||v_request; v_fecha := new.created_at;
  elsif tg_table_name='request_comment_mentions' then
    select pr.* into v_pedido from public.request_comments c join public.purchase_requests pr on pr.id=c.request_id where c.id=new.comment_id;
    select author_id into v_actor from public.request_comments where id=new.comment_id;
    v_request := v_pedido.id;
    if not public.can_access_purchase_request(v_request,new.mentioned_user_id) then return new; end if;
    v_users := array[new.mentioned_user_id]; v_title := 'Te mencionaron en '||coalesce(v_pedido.title,'un pedido');
    v_body := coalesce((select nullif(btrim(username),'')||' te mencionó. ' from public.profiles where id=v_actor),'')||'Abrí el pedido para ver el mensaje.';
    select created_at into v_fecha from public.request_comments where id=new.comment_id;
    v_key := 'comentario:'||new.comment_id; v_tag := 'compra-mensaje:'||v_request;
  else
    if new.status is not distinct from old.status or new.status='pendiente' then return new; end if;
    v_request := new.request_id; v_actor := auth.uid();
    select * into v_pedido from public.purchase_requests where id=v_request;
    -- Los renglones que cambian juntos (mismo pedido y estado, en una ventana
    -- de 2 minutos) salen en un solo aviso que se manda al cerrar la ventana.
    v_title := case new.status when 'en_panol' then 'Material enviado a pañol' when 'pedido' then 'Material pedido'
      when 'parcial' then 'Material recibido en parte' when 'recibido' then 'Material recibido'
      when 'cancelado' then 'Material cancelado' else 'Material actualizado' end;
    v_ventana := floor(extract(epoch from now())/120);
    v_key := 'items:'||v_request||':'||new.status||':'||v_ventana;
    v_disponible := to_timestamp((v_ventana+1)*120); v_agrupar := true;
    v_tag := 'compra:'||v_request; v_fecha := coalesce(new.status_changed_at,new.updated_at,new.created_at);
  end if;
  -- Pedido y obra: el aviso se entiende sin abrir la app.
  v_contexto := concat_ws(' · ', nullif(btrim(v_pedido.title),''),
    (select 'Obra '||o.codigo from public.produccion_obras o where o.id=v_pedido.project_id
      and position(o.codigo in coalesce(v_pedido.title,''))=0));
  if tg_table_name='purchase_request_items' then
    v_body := concat_ws(' · ', new.description, v_contexto);
    v_extra := jsonb_build_object('primero', left(new.description,120), 'contexto', v_contexto);
  elsif tg_table_name='purchase_requests' then
    v_body := v_contexto;
  end if;
  perform public.notificaciones_push_encolar(coalesce(v_users,public.notificaciones_compra_audiencia(v_request)),v_actor,
    'compras',v_key,jsonb_build_object('title',left(v_title,100),'body',left(coalesce(v_body,''),240),
      'url','/compras?open='||v_request,'tag',v_tag,'clave','compra:'||v_request,'fecha',v_fecha,
      'urgency',case when v_pedido.priority='urgente' then 'high' else 'normal' end) || v_extra,
    now() + interval '24 hours', v_disponible, v_agrupar);
  return new;
end;
$function$;
