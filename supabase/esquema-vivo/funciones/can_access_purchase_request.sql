CREATE OR REPLACE FUNCTION public.can_access_purchase_request(p_request_id uuid, p_uid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p_uid is not null and (
    public.is_purchase_user(p_uid)
    or exists (
      select 1
      from public.purchase_requests pr
      where pr.id = p_request_id
        and (pr.created_by = p_uid or pr.assigned_to = p_uid)
    )
    or exists (
      select 1
      from public.request_followers rf
      where rf.request_id = p_request_id
        and rf.user_id = p_uid
    )
    or public.same_role_as_request(p_request_id, p_uid)
  );
$function$;
