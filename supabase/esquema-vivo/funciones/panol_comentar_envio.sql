CREATE OR REPLACE FUNCTION public.panol_comentar_envio(p_envio uuid, p_texto text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_sede text;
begin
  if coalesce(btrim(p_texto), '') = '' then
    return;
  end if;

  select sede into v_sede
  from public.panol_envios
  where id = p_envio;

  if v_sede is null then
    raise exception 'Envio inexistente';
  end if;

  if not public.can_see_envio(v_sede, v_uid) then
    raise exception 'Sin permiso';
  end if;

  insert into public.panol_envio_eventos(envio_id, tipo, nota, actor_id)
  values (p_envio, 'comentario', btrim(p_texto), v_uid);
end;
$function$;
