CREATE OR REPLACE FUNCTION public.consumibles_exigir_firma()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_firma jsonb;
begin
  if new.tipo <> 'retiro' or current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  v_firma := public.retiro_exigir_firma(
    jsonb_build_object('empleado_id', new.empleado_id, 'nfc_uid', new.nfc_uid, 'autorizacion_id', new.retiro_autorizacion_id),
    new.sede);
  if v_firma ->> 'metodo_firma' is not null then
    new.metodo_firma := v_firma ->> 'metodo_firma';
  end if;
  if v_firma ->> 'metodo_firma' is distinct from 'pin' then
    new.retiro_autorizacion_id := null;
  end if;
  return new;
end;
$function$;
