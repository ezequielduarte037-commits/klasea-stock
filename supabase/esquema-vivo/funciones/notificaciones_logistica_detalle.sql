CREATE OR REPLACE FUNCTION public.notificaciones_logistica_detalle(v_evento jsonb)
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
declare v_fecha date; v_hora text; v_recursos text; v_paradas text; v_hoy date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
begin
  if v_evento->>'estado' in ('fecha_propuesta','fecha_aceptada') then
    v_fecha := coalesce((v_evento->>'fecha_propuesta')::date,(v_evento->>'fecha_solicitada')::date,(v_evento->>'fecha')::date);
    v_hora := coalesce(v_evento->>'hora_propuesta',v_evento->>'hora_solicitada',v_evento->>'hora');
  else
    v_fecha := coalesce((v_evento->>'fecha_confirmada')::date,(v_evento->>'fecha_solicitada')::date,(v_evento->>'fecha')::date);
    v_hora := coalesce(v_evento->>'hora_confirmada',v_evento->>'hora_solicitada',v_evento->>'hora');
  end if;
  select string_agg(case when coalesce(t->>'cantidad','1')='1' then '' else (t->>'cantidad')||' ' end ||
    case t->>'tipo' when 'hidrogrua' then 'Hidrogrúa' when 'grua' then 'Grúa' when 'camion' then 'Camión'
      when 'flete' then 'Flete' when 'motomensajeria' then 'Motomensajería' else 'Transporte' end, ' + ')
    into v_recursos from jsonb_array_elements(case when jsonb_typeof(v_evento->'transportes')='array' then v_evento->'transportes' else '[]'::jsonb end) t;
  if v_recursos is null then v_recursos := case v_evento->>'tipo_transporte'
    when 'hidrogrua' then 'Hidrogrúa' when 'grua' then 'Grúa' when 'camion' then 'Camión'
    when 'flete' then 'Flete' when 'motomensajeria' then 'Motomensajería' else null end; end if;
  select string_agg(coalesce(nullif(p->>'lugar',''),nullif(p->>'direccion','')), ' → ') into v_paradas
    from jsonb_array_elements(case when jsonb_typeof(v_evento->'paradas')='array' then v_evento->'paradas' else '[]'::jsonb end) p;
  return left(concat_ws(' · ',nullif(coalesce(v_evento->>'carga',v_evento->>'titulo'),''),nullif(v_evento->>'obra',''),
    -- "Hoy 13:00" o "Mañana 08:30" se lee de un vistazo en la pantalla bloqueada.
    case when v_fecha is not null then case v_fecha - v_hoy when 0 then 'Hoy' when 1 then 'Mañana' else to_char(v_fecha,'DD/MM') end
      || case when nullif(v_hora,'') is not null then ' '||left(v_hora,5) else ' · horario a coordinar' end end,
    v_recursos,v_paradas),240);
end;
$function$;
