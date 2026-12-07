CREATE OR REPLACE FUNCTION public.es_tecnica_o_admin(p_user_id uuid DEFAULT auth.uid())
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.profiles p
     where p.id = p_user_id
       and (
         lower(coalesce(p.role::text, '')) in ('admin', 'tecnica')
         or p.id = 'b93b4fda-590a-41b7-8382-317aa74917e1'::uuid  -- ezequiel.adm
       )
  );
$function$;
