CREATE OR REPLACE FUNCTION public.panol_set_estado(p_envio uuid, p_estado text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_old text;
begin
  if p_estado not in ('borrador','enviado','en_preparacion','parcial','recibido','cerrado','cancelado') then
    raise exception 'Estado de envio invalido: %', p_estado;
  end if;

  if not public.is_panol_manager(v_uid) then
    raise exception 'Solo Compras/Admin cambian el estado del envio';
  end if;

  select estado into v_old from public.panol_envios where id = p_envio;

  update public.panol_envios
     set estado = p_estado,
         closed_at = case when p_estado in ('cerrado','cancelado') then now() else closed_at end,
         updated_at = now()
   where id = p_envio;

  insert into public.panol_envio_eventos(envio_id, tipo, estado_anterior, estado_nuevo, actor_id)
  values (p_envio, 'estado', v_old, p_estado, v_uid);
end;
$function$;
