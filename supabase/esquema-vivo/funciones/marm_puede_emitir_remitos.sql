CREATE OR REPLACE FUNCTION public.marm_puede_emitir_remitos()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and (coalesce(p.is_admin, false) or p.role::text in ('admin', 'tecnica', 'oficina'))
      and coalesce((to_jsonb(p)->>'activo')::boolean, true)
      and not coalesce((to_jsonb(p)->>'is_demo')::boolean, false)
  );
$function$;
