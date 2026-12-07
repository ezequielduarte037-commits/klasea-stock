CREATE OR REPLACE FUNCTION public.vincular_movimiento_laminacion_a_obra()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.produccion_obra_id is null then
    select po.id into new.produccion_obra_id
    from public.produccion_obras po
    where public.normalizar_codigo_obra(po.codigo) =
          public.normalizar_codigo_obra(coalesce(new.destino, new.obra))
      and public.normalizar_codigo_obra(coalesce(new.destino, new.obra)) <> ''
    limit 1;
  end if;
  return new;
end;
$function$;
