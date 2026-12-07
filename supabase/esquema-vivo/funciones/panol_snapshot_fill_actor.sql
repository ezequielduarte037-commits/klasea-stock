CREATE OR REPLACE FUNCTION public.panol_snapshot_fill_actor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.egreso_por is null and auth.uid() is not null then
    new.egreso_por := auth.uid();
  end if;
  return new;
end;
$function$;
