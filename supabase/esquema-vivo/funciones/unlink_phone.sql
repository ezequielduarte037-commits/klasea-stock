CREATE OR REPLACE FUNCTION public.unlink_phone()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  delete from public.user_phones where user_id = auth.uid();
end;
$function$;
