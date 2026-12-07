CREATE OR REPLACE FUNCTION public.torneria_sincronizar_cantidad_resultado()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_operacion uuid;
begin
  if new.es_resultado
     and old.cantidad is distinct from new.cantidad then
    update public.torneria_operacion_items
       set cantidad_requerida = new.cantidad,
           updated_at = now()
     where item_id = new.id;

    for v_operacion in
      select operacion_id
        from public.torneria_operacion_items
       where item_id = new.id
    loop
      perform public.torneria_recalcular_operacion(v_operacion);
    end loop;
  end if;
  return new;
end;
$function$;
