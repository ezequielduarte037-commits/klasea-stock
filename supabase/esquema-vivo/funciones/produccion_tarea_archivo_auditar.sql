CREATE OR REPLACE FUNCTION public.produccion_tarea_archivo_auditar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row jsonb;
  v_actor uuid := auth.uid();
  v_actor_nombre text;
begin
  if tg_op = 'DELETE' then
    v_row := to_jsonb(old);
  else
    v_row := to_jsonb(new);
  end if;

  select p.username
    into v_actor_nombre
    from public.profiles p
   where p.id = v_actor;

  insert into public.produccion_tarea_archivos_auditoria (
    archivo_id,
    linea_proceso_tarea_id,
    accion,
    nombre_archivo,
    datos_antes,
    datos_despues,
    actor_id,
    actor_nombre
  )
  values (
    (v_row ->> 'id')::uuid,
    (v_row ->> 'linea_proceso_tarea_id')::uuid,
    lower(tg_op),
    v_row ->> 'nombre_archivo',
    case when tg_op = 'INSERT' then null else to_jsonb(old) end,
    case when tg_op = 'DELETE' then null else to_jsonb(new) end,
    v_actor,
    coalesce(v_actor_nombre, 'sistema')
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;
