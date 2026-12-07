CREATE OR REPLACE FUNCTION public.panol_solicitud_item_control_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sede text;
  v_consumible boolean := false;
  v_stock numeric := 0;
begin
  if new.material_id is not null then
    select coalesce(m.es_consumible, false)
      into v_consumible
      from public.panol_materiales m
     where m.id = new.material_id;
    new.es_consumible := coalesce(v_consumible, false);
  else
    new.es_consumible := coalesce(new.es_consumible, false);
  end if;

  select s.sede_origen
    into v_sede
    from public.panol_solicitudes s
   where s.id = new.solicitud_id;

  if new.material_id is not null and not new.es_consumible and v_sede is not null then
    v_stock := public.panol_stock_disponible(new.material_id, v_sede);
    if new.estado in ('pendiente', 'preparado', 'reemplazado')
       and coalesce(new.cantidad, 0) > v_stock then
      new.estado := 'faltante';
      new.faltante_auto := true;
      new.stock_disponible_al_marcar := v_stock;
    elsif new.estado <> 'faltante' then
      new.faltante_auto := false;
      new.stock_disponible_al_marcar := null;
    end if;
  elsif new.estado <> 'faltante' then
    new.faltante_auto := false;
    new.stock_disponible_al_marcar := null;
  end if;

  if new.estado = 'faltante' and new.stock_disponible_al_marcar is null then
    new.stock_disponible_al_marcar := case
      when new.material_id is null or new.es_consumible then 0
      else public.panol_stock_disponible(new.material_id, v_sede)
    end;
  end if;

  return new;
end;
$function$;
