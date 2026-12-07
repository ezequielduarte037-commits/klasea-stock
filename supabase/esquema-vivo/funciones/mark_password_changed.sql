CREATE OR REPLACE FUNCTION public.mark_password_changed()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.profiles
     set must_change_password = false
   where id = auth.uid();
end;
$function$;
