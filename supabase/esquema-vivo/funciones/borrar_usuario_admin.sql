CREATE OR REPLACE FUNCTION public.borrar_usuario_admin(p_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  DELETE FROM public.profiles   WHERE id      = p_user_id;
  DELETE FROM auth.identities   WHERE user_id = p_user_id;
  DELETE FROM auth.sessions     WHERE user_id = p_user_id;
  DELETE FROM auth.users        WHERE id      = p_user_id;
END;
$function$;
