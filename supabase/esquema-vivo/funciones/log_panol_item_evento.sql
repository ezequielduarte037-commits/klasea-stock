CREATE OR REPLACE FUNCTION public.log_panol_item_evento()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.estado is distinct from old.estado then
    insert into public.panol_envio_eventos(envio_id, item_id, tipo, estado_anterior, estado_nuevo, nota, actor_id)
    values (new.envio_id, new.id, 'item_estado', old.estado, new.estado, new.nota, coalesce(new.marcado_por, auth.uid()));
  end if;
  return new;
end;
$function$;
