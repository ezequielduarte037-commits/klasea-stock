CREATE OR REPLACE FUNCTION public.panol_snapshot_hereda_adicional()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.purchase_request_id is not null then
    select coalesce(pr.es_adicional, new.es_adicional) into new.es_adicional
    from public.purchase_requests pr where pr.id = new.purchase_request_id;
  end if;
  return new;
end $function$;
