CREATE OR REPLACE FUNCTION public.consumibles_empresa_empleado(p_id uuid, OUT empresa text, OUT externo boolean)
 RETURNS record
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select c.nombre,coalesce(e.externo,false) from public.rrhh_empleados e
  left join public.rrhh_contratistas c on c.id=e.contratista_id
  where e.id=p_id and public.panol_es_operador_solicitudes(auth.uid());
$function$;
