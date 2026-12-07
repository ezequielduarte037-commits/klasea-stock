CREATE OR REPLACE FUNCTION public.consumibles_externos()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select case when not public.panol_es_operador_solicitudes(auth.uid()) then null else jsonb_build_object(
   'empresas',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre) order by c.nombre)
     from public.rrhh_contratistas c where coalesce(c.activo,true) and (c.externo or exists(
       select 1 from public.rrhh_empleados e where e.contratista_id=c.id and e.externo and coalesce(e.activo,true)))),'[]'::jsonb),
   'personas',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'contratista_id',e.contratista_id,'empresa',c.nombre))
     from public.rrhh_empleados e left join public.rrhh_contratistas c on c.id=e.contratista_id
     where e.externo and coalesce(e.activo,true)),'[]'::jsonb)
 ) end;
$function$;
