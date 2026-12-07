CREATE OR REPLACE FUNCTION public.revision_etapa_ajustar(p_etapa uuid, p_semanas numeric, p_dias numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform public.revision_etapa_dueno(p_etapa);
  if p_dias is not null and (p_dias <= 0 or p_dias > 365) then raise exception 'Los días tienen que estar entre 1 y 365.'; end if;
  if p_semanas is not null and abs(p_semanas) > 104 then raise exception 'La semana tiene que estar a menos de dos años del desmolde.'; end if;
  if p_semanas is not null then
    insert into public.fechas_offsets(evento_key, modelo, semanas, referencia, updated_at)
    values ('linea_proceso:' || p_etapa, '*', p_semanas, 'desmolde', now())
    on conflict (evento_key, modelo) do update set semanas = excluded.semanas, referencia = 'desmolde', updated_at = now();
  end if;
  if p_dias is not null then update public.linea_procesos set dias_estimados = p_dias where id = p_etapa; end if;
end;
$function$;
