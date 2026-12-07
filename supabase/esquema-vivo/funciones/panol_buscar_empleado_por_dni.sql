CREATE OR REPLACE FUNCTION public.panol_buscar_empleado_por_dni(p_dni text)
 RETURNS TABLE(empleado_id uuid, dni text, nombre text, grupo text, sede text, activo boolean, nfc_uid text, foto_url text, nfc_asignado_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_dni text := regexp_replace(coalesce(p_dni, ''), '[^0-9]', '', 'g');
begin
  if not public.panol_puede_gestionar_nfc(auth.uid()) then
    raise exception 'No tenés permiso para gestionar tarjetas NFC.';
  end if;
  if length(v_dni) < 5 or length(v_dni) > 10 then
    raise exception 'Ingresá un DNI válido.';
  end if;

  return query
  select
    e.id,
    e.dni::text,
    e.nombre::text,
    e.grupo::text,
    e.sede::text,
    coalesce(e.activo, true),
    e.nfc_uid::text,
    e.foto_url::text,
    e.nfc_asignado_at
  from public.rrhh_empleados e
  where regexp_replace(e.dni::text, '[^0-9]', '', 'g') = v_dni
    and coalesce(e.activo, true)
  limit 1;
end;
$function$;
