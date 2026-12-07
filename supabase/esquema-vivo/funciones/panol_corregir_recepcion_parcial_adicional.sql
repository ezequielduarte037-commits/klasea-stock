CREATE OR REPLACE FUNCTION public.panol_corregir_recepcion_parcial_adicional()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_recibido numeric;
begin
  if lower(coalesce(new.source, '')) = 'addon' then
    new.es_adicional := true;
  end if;

  if lower(coalesce(new.source, '')) <> 'addon'
     or lower(coalesce(new.recepcion_estado, '')) <> 'recibido'
     or coalesce(new.cantidad, 0) <= 0 then
    return new;
  end if;

  if nullif(replace(coalesce(new.recepcion_cantidad_recibida, ''), ',', '.'), '') ~ '^[0-9]+(\.[0-9]+)?$' then
    v_recibido := replace(new.recepcion_cantidad_recibida, ',', '.')::numeric;
  else
    return new;
  end if;

  if v_recibido > 0 and v_recibido < new.cantidad then
    new.recepcion_estado := 'parcial';
    if new.estado in ('en_panol', 'recibido') then
      new.estado := 'parcial';
    end if;
  end if;
  return new;
end;
$function$;
