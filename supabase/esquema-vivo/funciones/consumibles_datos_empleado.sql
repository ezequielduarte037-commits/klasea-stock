CREATE OR REPLACE FUNCTION public.consumibles_datos_empleado(p_id uuid, OUT nombre text, OUT dni text)
 RETURNS record
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select e.nombre, e.dni
    from public.rrhh_empleados e
   where e.id = p_id
     and public.panol_es_operador_solicitudes(auth.uid());
$function$;
