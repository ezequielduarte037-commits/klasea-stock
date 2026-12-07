CREATE OR REPLACE FUNCTION public.revision_actualizar_avance(p_revision uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_total integer; v_hechos integer;
begin
  select count(*), count(respuesta) into v_total, v_hechos from public.revision_items where revision_id = p_revision;
  update public.revisiones_tecnicas set total = v_total, respondidos = v_hechos,
    estado = case when v_hechos = 0 then 'pendiente' when v_hechos >= v_total then 'hecha' else 'en_curso' end,
    completada_at = case when v_hechos >= v_total then coalesce(completada_at, now()) end,
    completada_por = case when v_hechos >= v_total then coalesce(completada_por, auth.uid()) end
  where id = p_revision;
end;
$function$;
