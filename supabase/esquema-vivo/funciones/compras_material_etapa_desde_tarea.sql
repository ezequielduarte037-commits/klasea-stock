CREATE OR REPLACE FUNCTION public.compras_material_etapa_desde_tarea()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.linea_proceso_tarea_id is not null then
    select tarea.linea_proceso_id
      into new.linea_proceso_id
      from public.linea_proceso_tareas tarea
     where tarea.id = new.linea_proceso_tarea_id;
  end if;
  return new;
end;
$function$;
