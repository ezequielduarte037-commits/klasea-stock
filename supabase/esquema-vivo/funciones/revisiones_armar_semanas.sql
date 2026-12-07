CREATE OR REPLACE FUNCTION public.revisiones_armar_semanas(p_modelo text, p_desde date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_antes integer; v_despues integer; v_inicio integer; v_lote record; v_rev uuid; v_n integer := 0;
begin
  select ceil(semanas_antes_desmolde)::integer, ceil(semanas_despues_desmolde)::integer into v_antes, v_despues
  from public.lineas_produccion where nombre = 'K' || p_modelo and activa limit 1;
  delete from public.revisiones_tecnicas r where r.modelo = p_modelo and r.tipo = 'semana'
    and not exists (select 1 from public.revision_items i where i.revision_id = r.id and i.respuesta is not null);
  if v_antes is null or v_despues is null then return 0; end if;
  select coalesce(max(orden), 0) into v_inicio from public.revisiones_tecnicas where modelo = p_modelo;
  for v_lote in
    select w, row_number() over (order by w) - 1 as n
    from generate_series(-v_antes, v_despues) w
    where not exists (select 1 from public.revision_items i where i.modelo = p_modelo and i.tipo = 'semana' and i.semana = w)
  loop
    insert into public.revisiones_tecnicas(modelo, tipo, titulo, orden, semana, dia, total)
    select p_modelo, 'semana',
      case when v_lote.w = 0 then 'Semana del desmolde'
        when v_lote.w < 0 then abs(v_lote.w) || case when v_lote.w = -1 then ' semana' else ' semanas' end || ' antes del desmolde'
        when v_lote.w = v_despues then 'Semana de la botadura'
        else 'Semana ' || v_lote.w || ' después del desmolde' end,
      v_inicio + v_n + 1, date_trunc('week', h.dia)::date, h.dia, 1
    from public.revision_dias_habiles(p_desde, v_lote.n::integer + 1) h where h.n = v_lote.n
    returning id into v_rev;
    insert into public.revision_items(revision_id, modelo, tipo, semana, orden, contexto)
    values (v_rev, p_modelo, 'semana', v_lote.w, 0, jsonb_build_object('semana', v_lote.w, 'desde', -v_antes, 'hasta', v_despues));
    v_n := v_n + 1;
  end loop;
  return v_n;
end;
$function$;
