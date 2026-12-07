CREATE OR REPLACE FUNCTION public.tecnica_autorizadores()
 RETURNS TABLE(id uuid, usuario text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p.id, p.username::text
    from public.profiles p
   where public.es_tecnica_o_admin(p.id)
     and coalesce(p.activo, true)
     and (exists (select 1 from public.tecnica_pines t where t.profile_id = p.id)
          or exists (select 1 from public.tecnica_codigos c
                      where c.tecnico_id = p.id and c.usado_at is null
                        and c.anulado_at is null and c.vence_at > now()))
   order by p.username;
$function$;
