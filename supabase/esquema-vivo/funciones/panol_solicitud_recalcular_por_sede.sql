CREATE OR REPLACE FUNCTION public.panol_solicitud_recalcular_por_sede()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if old.sede_origen is distinct from new.sede_origen then
    update public.panol_solicitud_items
       set cantidad = cantidad,
           estado = case
             when estado = 'faltante' and faltante_auto then 'pendiente'
             else estado
           end
     where solicitud_id = new.id
       and estado in ('pendiente', 'preparado', 'reemplazado', 'faltante');
  end if;
  return new;
end;
$function$;
