CREATE OR REPLACE FUNCTION public.panol_faltante_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.panol_faltantes_compras_historial(
    faltante_id, accion, estado_anterior, estado_nuevo,
    datos_anteriores, datos_nuevos, actor_id
  )
  values (
    new.id,
    case when tg_op = 'INSERT' then 'creado' else 'actualizado' end,
    case when tg_op = 'UPDATE' then old.estado end,
    new.estado,
    case when tg_op = 'UPDATE' then to_jsonb(old) end,
    to_jsonb(new),
    auth.uid()
  );
  return new;
end;
$function$;
