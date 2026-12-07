CREATE OR REPLACE FUNCTION public.prod_linea_muebles_set_nro()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.nro_pieza is null then
    update public.prod_lineas
       set nro_pieza_seq = nro_pieza_seq + 1
     where id = new.linea_id
    returning nro_pieza_seq into new.nro_pieza;

    -- Si la linea no existe el insert va a fallar igual por la foreign key,
    -- pero sin numero el trigger dejaria pasar un null silencioso.
    if new.nro_pieza is null then
      raise exception 'No existe la linea % para numerar la pieza', new.linea_id;
    end if;
  end if;
  return new;
end;
$function$;
