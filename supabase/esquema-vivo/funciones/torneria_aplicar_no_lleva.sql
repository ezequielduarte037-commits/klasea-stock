CREATE OR REPLACE FUNCTION public.torneria_aplicar_no_lleva()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_operacion uuid;
  v_otras integer;
begin
  if new.no_lleva is not distinct from old.no_lleva then
    return new;
  end if;

  if new.no_lleva then
    -- No se compra lo que no se lleva.
    new.compra_estado := 'no_aplica';
  end if;

  for v_operacion in
    select operacion_id
      from public.torneria_operacion_items
     where item_id = new.id
  loop
    select count(*)
      into v_otras
      from public.torneria_operacion_items oi
      join public.torneria_items i on i.id = oi.item_id
     where oi.operacion_id = v_operacion
       and oi.item_id <> new.id
       and i.activo
       and not i.no_lleva;

    if v_otras = 0 then
      update public.torneria_operaciones
         set activa = not new.no_lleva,
             updated_at = now()
       where id = v_operacion;
    end if;
  end loop;

  return new;
end;
$function$;
