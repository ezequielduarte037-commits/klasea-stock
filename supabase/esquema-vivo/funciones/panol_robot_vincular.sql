CREATE OR REPLACE FUNCTION public.panol_robot_vincular(p_sede text, p_nombre text DEFAULT 'Robot panol'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare v_id uuid; v_token text; v_uid uuid := auth.uid();
begin
  if p_sede not in ('Pampa','Chubut') or p_sede is null
     or not public.can_receive_envio(p_sede, v_uid) then
    raise exception 'Sin permiso para vincular el robot a esta sede' using errcode='42501';
  end if;
  v_token := replace(gen_random_uuid()::text,'-','') || replace(gen_random_uuid()::text,'-','');
  insert into public.panol_robots(nombre,sede,token_hash,created_by)
  values (left(coalesce(nullif(trim(p_nombre),''),'Robot panol'),80),p_sede,
    sha256(convert_to(v_token,'UTF8')),v_uid) returning id into v_id;
  return jsonb_build_object('id',v_id,'token',v_token,'sede',p_sede);
end;
$function$;
