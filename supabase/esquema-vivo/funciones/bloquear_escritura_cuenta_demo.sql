CREATE OR REPLACE FUNCTION public.bloquear_escritura_cuenta_demo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if public.es_cuenta_demo(auth.uid()) then
    raise exception 'La cuenta de presentacion es de solo lectura.'
      using errcode = '42501';
  end if;
  return null;
end;
$function$;
