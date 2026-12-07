CREATE OR REPLACE FUNCTION public.rrhh_guardar_ficha_operativa(p_empleado_id uuid, p_oficio_id uuid DEFAULT NULL::uuid, p_obra_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cerradas integer := 0;
  v_agregadas integer := 0;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if not public.rrhh_es_gestor(v_uid) then
    raise exception 'Sin permiso para editar la ficha operativa';
  end if;
  if not exists (select 1 from public.rrhh_empleados where id = p_empleado_id) then
    raise exception 'Empleado inexistente';
  end if;

  update public.rrhh_empleados
     set oficio_id = p_oficio_id
   where id = p_empleado_id;

  update public.rrhh_empleado_obras eo
     set hasta = current_date,
         updated_at = now()
   where eo.empleado_id = p_empleado_id
     and eo.hasta is null
     and not (eo.obra_id = any(coalesce(p_obra_ids, '{}'::uuid[])));
  get diagnostics v_cerradas = row_count;

  insert into public.rrhh_empleado_obras (empleado_id, obra_id, oficio_id, desde, created_by)
  select p_empleado_id, selected.obra_id, null, current_date, v_uid
    from unnest(coalesce(p_obra_ids, '{}'::uuid[])) as selected(obra_id)
   where not exists (
     select 1
     from public.rrhh_empleado_obras eo
     where eo.empleado_id = p_empleado_id
       and eo.obra_id = selected.obra_id
       and eo.hasta is null
   );
  get diagnostics v_agregadas = row_count;

  return jsonb_build_object(
    'ok', true,
    'cerradas', v_cerradas,
    'agregadas', v_agregadas
  );
end;
$function$;
