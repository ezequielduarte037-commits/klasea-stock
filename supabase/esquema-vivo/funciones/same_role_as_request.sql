CREATE OR REPLACE FUNCTION public.same_role_as_request(p_request_id uuid, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
    from public.purchase_requests pr
    join public.profiles creator on creator.id = pr.created_by
    join public.profiles viewer on viewer.id = p_uid
    where pr.id = p_request_id
      and viewer.role = creator.role
      and viewer.role in ('tecnica', 'oficina', 'panol')
  );
$function$;
