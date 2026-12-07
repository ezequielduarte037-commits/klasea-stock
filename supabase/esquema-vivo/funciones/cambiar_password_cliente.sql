CREATE OR REPLACE FUNCTION public.cambiar_password_cliente(p_uid uuid, p_password text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  UPDATE auth.users
  SET encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
      updated_at = now()
  WHERE id = p_uid;
END; $function$;
