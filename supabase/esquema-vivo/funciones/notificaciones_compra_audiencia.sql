CREATE OR REPLACE FUNCTION public.notificaciones_compra_audiencia(p_request uuid)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(array_agg(p.id),'{}'::uuid[]) from public.profiles p
  join public.purchase_requests pr on pr.id=p_request
  where coalesce((to_jsonb(p)->>'activo')::boolean,true) and p.role::text <> 'cliente' and public.can_access_purchase_request(pr.id,p.id)
    and (p.role::text='compras' or p.id in (pr.created_by,pr.assigned_to)
      or exists(select 1 from public.request_followers f where f.request_id=pr.id and f.user_id=p.id)
      or ((p.is_admin or p.role::text='admin') and pr.priority='urgente' and pr.assigned_to is null and pr.status in ('nuevo','en_revision')));
$function$;
