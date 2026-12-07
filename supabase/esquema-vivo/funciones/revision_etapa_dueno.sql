CREATE OR REPLACE FUNCTION public.revision_etapa_dueno(p_etapa uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_modelo text;
begin
  select substring(l.nombre from '^K([0-9]{2})$') into v_modelo
  from public.linea_procesos p join public.lineas_produccion l on l.id = p.linea_id where p.id = p_etapa;
  if v_modelo is null then raise exception 'La etapa no existe.'; end if;
  if not public.revision_es_dueno(v_modelo) then raise exception 'Sólo los dueños de la línea K% pueden cambiar su plan.', v_modelo; end if;
  return v_modelo;
end;
$function$;
