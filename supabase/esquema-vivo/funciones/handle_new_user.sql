CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
begin
  insert into public.profiles (id, username, role, is_admin)
  values (
    new.id,
    split_part(new.email, '@', 1),
    'panol', -- rol por defecto válido
    false
  );
  return new;
end;
$function$;
