CREATE OR REPLACE FUNCTION public.equipo_mover(p_equipo uuid, p_estado text, p_obra uuid DEFAULT NULL::uuid, p_obra_codigo text DEFAULT NULL::text, p_nota text DEFAULT NULL::text)
 RETURNS equipos
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_equipo public.equipos;
begin
  perform set_config('equipos.nota', coalesce(p_nota, ''), true);
  update public.equipos
     set estado = p_estado,
         obra_id = p_obra,
         obra_codigo = case when p_obra is null then nullif(trim(p_obra_codigo), '') else obra_codigo end
   where id = p_equipo
  returning * into v_equipo;
  perform set_config('equipos.nota', '', true);
  if v_equipo.id is null then
    raise exception 'No se encontró el equipo o no tenés permiso para moverlo';
  end if;
  return v_equipo;
end;
$function$;
