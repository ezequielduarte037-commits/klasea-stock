CREATE OR REPLACE FUNCTION public.panol_buscar_empleado_por_nfc(p_nfc_uid text)
 RETURNS TABLE(empleado_id uuid, dni text, nombre text, sede text, activo boolean, nfc_uid text, foto_url text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid text := upper(regexp_replace(coalesce(p_nfc_uid, ''), '[^0-9A-Za-z]', '', 'g'));
begin
  if not public.panol_puede_gestionar_nfc(auth.uid()) then
    raise exception 'No tenés permiso para gestionar tarjetas NFC.';
  end if;
  if length(v_uid) < 4 then return; end if;

  return query
  select
    e.id,
    e.dni::text,
    e.nombre::text,
    e.sede::text,
    coalesce(e.activo, true),
    e.nfc_uid::text,
    e.foto_url::text
  from public.rrhh_empleados e
  where upper(regexp_replace(coalesce(e.nfc_uid, ''), '[^0-9A-Za-z]', '', 'g')) = v_uid
  limit 1;
end;
$function$;
