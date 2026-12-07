CREATE OR REPLACE FUNCTION public.panol_robot_revocar(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
begin
  update public.panol_robots set revoked_at=now()
    where id=p_id and created_by=auth.uid();
  if not found then raise exception 'Robot inexistente o sin permiso' using errcode='42501'; end if;
end;
$function$;
