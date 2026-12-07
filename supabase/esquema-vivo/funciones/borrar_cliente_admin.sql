CREATE OR REPLACE FUNCTION public.borrar_cliente_admin(p_uid uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  DELETE FROM clientes   WHERE id = p_uid;
  DELETE FROM auth.users WHERE id = p_uid;
END; $function$;
