CREATE OR REPLACE FUNCTION public.produccion_material_auditar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row jsonb;
  v_linea_id uuid;
  v_actor uuid := auth.uid();
  v_actor_nombre text;
begin
  if tg_op = 'DELETE' then
    v_row := to_jsonb(old);
  else
    v_row := to_jsonb(new);
  end if;

  select lp.linea_id
    into v_linea_id
    from public.linea_procesos lp
   where lp.id = (v_row ->> 'linea_proceso_id')::uuid;

  select p.username
    into v_actor_nombre
    from public.profiles p
   where p.id = v_actor;

  insert into public.produccion_materiales_auditoria (
    registro_id,
    linea_id,
    linea_proceso_id,
    linea_proceso_tarea_id,
    material_id,
    accion,
    datos_antes,
    datos_despues,
    actor_id,
    actor_nombre
  )
  values (
    (v_row ->> 'id')::uuid,
    v_linea_id,
    (v_row ->> 'linea_proceso_id')::uuid,
    nullif(v_row ->> 'linea_proceso_tarea_id', '')::uuid,
    (v_row ->> 'material_id')::uuid,
    lower(tg_op),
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
