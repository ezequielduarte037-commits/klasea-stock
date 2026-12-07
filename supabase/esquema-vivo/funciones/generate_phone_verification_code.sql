CREATE OR REPLACE FUNCTION public.generate_phone_verification_code()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_code text;
  v_uid uuid;
begin
  v_uid := auth.uid();
  if v_uid is null then
    raise exception 'No autenticado';
  end if;

  v_code := lpad(floor(random() * 1000000)::int::text, 6, '0');

  insert into public.user_phones (user_id, pending_code, pending_code_expires_at)
  values (v_uid, v_code, now() + interval '10 minutes')
  on conflict (user_id) do update
    set pending_code            = excluded.pending_code,
        pending_code_expires_at = excluded.pending_code_expires_at,
        updated_at              = now();

  return v_code;
end;
$function$;
