CREATE OR REPLACE FUNCTION public.produccion_material_etapa_desde_tarea()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_proceso_id uuid;
begin
  if new.linea_proceso_tarea_id is not null then
    select t.linea_proceso_id
      into v_proceso_id
      from public.linea_proceso_tareas t
     where t.id = new.linea_proceso_tarea_id;

    if v_proceso_id is null then
      raise exception 'La tarea de producción indicada no existe';
    end if;

    new.linea_proceso_id := v_proceso_id;
  end if;

  return new;
end;
$function$;
