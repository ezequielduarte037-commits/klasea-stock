CREATE OR REPLACE FUNCTION public.compras_email_encolar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_tipo    text;
  v_request uuid;
  v_comment uuid;
  v_actor   uuid := auth.uid();
  v_rol     text;
  v_antes   text;
  v_nuevo   text;
  v_estado  text := 'pendiente';
  v_motivo  text;
  v_id      uuid;
begin
  if coalesce(current_setting('app.silenciar_mails_compras', true), '') = 'on' then
    return coalesce(new, old);
  end if;

  begin
    if tg_table_name = 'purchase_requests' and tg_op = 'INSERT' then
      v_tipo    := 'new_request';
      v_request := new.id;
      v_actor   := coalesce(v_actor, new.created_by);
    elsif tg_table_name = 'request_comments' and tg_op = 'INSERT' then
      v_tipo    := 'new_message';
      v_request := new.request_id;
      v_comment := new.id;
      v_actor   := coalesce(v_actor, new.author_id);
    elsif tg_table_name = 'purchase_requests' and tg_op = 'UPDATE' then
      if new.status is distinct from old.status then
        v_tipo  := 'status_update';
        v_antes := old.status;
        v_nuevo := new.status;
      elsif new.priority is distinct from old.priority then
        v_tipo  := 'priority_update';
        v_antes := old.priority;
        v_nuevo := new.priority;
      else
        return new;
      end if;
      v_request := new.id;
    else
      return coalesce(new, old);
    end if;

    if v_actor is not null then
      select p.role into v_rol from public.profiles p where p.id = v_actor;
    end if;

    if v_rol = 'compras' then
      v_estado := 'omitido';
      v_motivo := 'Lo hizo compras: no se le avisa a compras de lo propio.';
    elsif v_rol = 'admin' and v_tipo <> 'new_request' then
      v_estado := 'omitido';
      v_motivo := 'Mensaje o cambio de un admin: suele ser compras respondiendo.';
    end if;

    insert into public.compras_emails (
      tipo, origen, request_id, comment_id, actor_id, valor_antes, valor_nuevo, estado, motivo
    )
    values (
      v_tipo, 'base', v_request, v_comment, v_actor, v_antes, v_nuevo, v_estado, v_motivo
    )
    returning id into v_id;

    if v_estado = 'pendiente' then
      -- Sin headers de autorizacion a proposito: la funcion corre con
      -- verify_jwt = false (ver supabase/config.toml) y no confia en lo que le
      -- mandan, solo en la fila que lee de la base con este id.
      perform net.http_post(
        url                  := 'https://fiwugzjeegzlgclfayfd.supabase.co/functions/v1/notificar-email-compras',
        body                 := jsonb_build_object('emailId', v_id),
        headers              := jsonb_build_object('Content-Type', 'application/json'),
        timeout_milliseconds := 5000
      );
    end if;
  exception when others then
    raise warning 'compras_email_encolar: no se pudo encolar el aviso (%): %', v_tipo, sqlerrm;
  end;

  return coalesce(new, old);
end
$function$;
