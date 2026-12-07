CREATE OR REPLACE FUNCTION public.panol_obra_cierre_on_estado()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'INSERT' then
    if new.estado = 'terminada' then
      perform public.panol_generar_cierre_obra(new.id);
    end if;
    return new;
  end if;

  if new.estado = 'terminada' then
    perform public.panol_generar_cierre_obra(new.id);
  elsif old.estado = 'terminada' and new.estado is distinct from 'terminada' then
    -- Marca también cierres conciliados: sin esto, sincronizar reabriría un ciclo
    -- nuevo aunque la obra nunca se haya reabierto después de conciliar.
    update public.panol_obra_cierres
       set obra_reabierta_at = now()
     where obra_id = new.id
       and (
         estado in ('pendiente', 'en_revision')
         or (
           estado = 'conciliada'
           and (
             obra_reabierta_at is null
             or obra_reabierta_at <= coalesce(conciliada_at, created_at)
           )
         )
       );
    perform public.panol_cierre_registrar_evento(c.id, 'obra_reabierta', jsonb_build_object('estado', new.estado))
      from public.panol_obra_cierres c
     where c.obra_id = new.id
       and c.obra_reabierta_at is not null
       and c.obra_reabierta_at > now() - interval '1 second';
  end if;
  return new;
end;
$function$;
