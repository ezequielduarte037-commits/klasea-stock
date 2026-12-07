CREATE OR REPLACE FUNCTION public.materiales_adicional_recepcion_parcial()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_recibido numeric;
begin
  if new.source='adicional_obra' and new.recepcion_estado='recibido' and new.cantidad>0
     and replace(coalesce(new.recepcion_cantidad_recibida,''),',','.') ~ '^[0-9]+(\.[0-9]+)?$' then
    v_recibido := replace(new.recepcion_cantidad_recibida,',','.')::numeric;
    if v_recibido>0 and v_recibido<new.cantidad then
      new.recepcion_estado := 'parcial';
      if new.estado in ('en_panol','recibido') then new.estado := 'parcial'; end if;
    end if;
  end if;
  return new;
end;
$function$;
