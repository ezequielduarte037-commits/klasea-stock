CREATE OR REPLACE FUNCTION public.panol_desvincular_tarjeta_nfc(p_empleado_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_emp public.rrhh_empleados%rowtype;
begin
  if not public.panol_puede_gestionar_nfc(auth.uid()) then
    raise exception 'No tenés permiso para gestionar tarjetas NFC.';
  end if;

  select * into v_emp
  from public.rrhh_empleados
  where id = p_empleado_id
  for update;

  if not found then raise exception 'El empleado no existe en RRHH.'; end if;
  if nullif(btrim(coalesce(v_emp.nfc_uid, '')), '') is null then return; end if;

  update public.rrhh_empleados
  set nfc_uid = null, nfc_asignado_at = null, nfc_asignado_por = auth.uid()
  where id = p_empleado_id;

  insert into public.rrhh_empleados_nfc_historial (
    empleado_id, empleado_dni, empleado_nombre, accion,
    nfc_uid_anterior, nfc_uid_nuevo,
    foto_url_anterior, foto_url_nueva, actor_id
  ) values (
    v_emp.id, v_emp.dni::text, v_emp.nombre::text, 'desvinculacion',
    v_emp.nfc_uid, null,
    v_emp.foto_url, v_emp.foto_url, auth.uid()
  );
end;
$function$;
