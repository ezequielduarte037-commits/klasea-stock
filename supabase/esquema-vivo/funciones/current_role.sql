CREATE OR REPLACE FUNCTION public."current_role"()
 RETURNS user_role
 LANGUAGE sql
 STABLE
AS $function$
  select role from public.profiles where id = auth.uid()
$function$;
