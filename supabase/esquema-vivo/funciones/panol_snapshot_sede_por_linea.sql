CREATE OR REPLACE FUNCTION public.panol_snapshot_sede_por_linea()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_cod text;
begin
  if new.obra_id is not null
     and not (coalesce(new.stock_sede, '') <> ''
              and (lower(coalesce(new.recepcion_estado, '')) in ('recibido', 'parcial')
                   or lower(coalesce(new.estado, '')) in ('en_panol', 'recibido', 'parcial', 'egresado'))) then
    select codigo into v_cod from public.produccion_obras where id = new.obra_id;
    if v_cod is not null then
      new.stock_sede := case when split_part(v_cod,'-',1) = '85' then 'Pampa' else 'Chubut' end;
    end if;
  end if;
  return new;
end $function$;
