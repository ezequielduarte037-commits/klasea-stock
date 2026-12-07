CREATE OR REPLACE FUNCTION public.revisiones_push_recordatorios(p_titulo text DEFAULT 'Tu revisión de hoy'::text, p_dia date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_hoy date := coalesce(p_dia, (now() at time zone 'America/Argentina/Buenos_Aires')::date); v_row record; v_count integer := 0;
begin
  if extract(isodow from v_hoy) > 5 then return 0; end if;
  for v_row in
    select d.user_id,
      string_agg(distinct 'K' || r.modelo, ', ') lineas,
      bool_or(r.tipo = 'inicio') inicio,
      sum(r.total - r.respondidos) filter (where r.tipo = 'productos') productos,
      bool_or(r.tipo = 'condicionante') condicionante,
      min(r.titulo) filter (where r.tipo = 'semana') semana,
      count(*) filter (where r.dia < v_hoy) atrasados
    from public.revision_duenos d
    join public.revisiones_tecnicas r on r.modelo = d.modelo and r.estado <> 'hecha' and r.dia <= v_hoy
    group by d.user_id
  loop
    v_count := v_count + public.notificaciones_push_encolar(array[v_row.user_id], null, 'revisiones',
      'revisiones-dia:' || v_hoy || ':' || md5(p_titulo),
      jsonb_build_object('title', p_titulo || ' · ' || v_row.lineas,
        'body', concat_ws(' · ',
          case when v_row.inicio then 'Primero: cuántas semanas dura la producción' end,
          case when v_row.condicionante then 'un condicionante, si se te ocurre' end,
          v_row.semana,
          case when v_row.productos > 0 then v_row.productos || ' productos de la matriz' end,
          case when v_row.atrasados > 0 then v_row.atrasados || ' pendientes de días anteriores' end),
        'url', '/revisiones', 'tag', 'revisiones-dia'),
      now() + interval '14 hours');
  end loop;
  return v_count;
end;
$function$;
