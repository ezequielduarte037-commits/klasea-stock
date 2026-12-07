CREATE OR REPLACE FUNCTION public.equipos_sellar()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  -- El código acompaña siempre al barco elegido.
  if new.obra_id is not null then
    new.obra_codigo := (select o.codigo from public.produccion_obras o where o.id = new.obra_id);
  end if;
  if tg_op = 'UPDATE' then
    -- Las fechas se completan solas al pasar de estado (en la carga inicial no:
    -- ahí la fecha de hoy sería mentira).
    if old.estado = 'comprado' and new.estado <> 'comprado' and new.fecha_retiro is null then
      new.fecha_retiro := current_date;
    end if;
    if old.estado in ('pedido', 'comprado') and new.estado not in ('pedido', 'comprado') and new.fecha_ingreso is null then
      new.fecha_ingreso := current_date;
    end if;
    if old.estado <> 'instalado' and new.estado = 'instalado' and new.fecha_instalacion is null then
      new.fecha_instalacion := current_date;
    end if;
  else
    new.created_by := coalesce(new.created_by, auth.uid());
  end if;
  if new.estado <> 'pedido' then
    new.urgente := false;
  end if;
  new.updated_at := now();
  new.updated_by := coalesce(auth.uid(), new.updated_by);
  return new;
end;
$function$;
