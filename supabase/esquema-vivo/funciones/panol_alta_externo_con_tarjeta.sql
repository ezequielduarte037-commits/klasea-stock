CREATE OR REPLACE FUNCTION public.panol_alta_externo_con_tarjeta(p_id uuid, p_nombre text, p_empresa text, p_dni text DEFAULT NULL::text, p_sede text DEFAULT NULL::text, p_nfc_uid text DEFAULT NULL::text, p_foto_url text DEFAULT NULL::text, p_autorizacion_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid text := upper(regexp_replace(coalesce(p_nfc_uid, ''), '[^0-9A-Za-z]', '', 'g'));
  v_alta jsonb;
  v_emp_id uuid;
begin
  if not public.panol_puede_gestionar_nfc(auth.uid()) then
    raise exception 'No tenés permiso para gestionar tarjetas NFC.';
  end if;
  if length(v_uid) < 4 then
    raise exception 'Apoyá la tarjeta que se le va a dar.';
  end if;

  v_alta := public.consumibles_alta_externo(coalesce(p_id, gen_random_uuid()), p_nombre, p_empresa, p_dni, p_sede);
  v_emp_id := (v_alta ->> 'id')::uuid;
  if coalesce((v_alta ->> 'activo')::boolean, true) = false then
    raise exception '% figura dado de baja en RRHH.', v_alta ->> 'nombre';
  end if;

  perform 1 from public.panol_asignar_tarjeta_nfc(v_emp_id, v_uid, p_foto_url, p_autorizacion_id);

  return v_alta || jsonb_build_object('nfc_uid', v_uid);
end;
$function$;
