CREATE OR REPLACE FUNCTION public.panol_cierre_sincronizar_terminadas()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_n int := 0;
  r record;
begin
  for r in
    select id from public.produccion_obras where estado = 'terminada'
  loop
    if public.panol_generar_cierre_obra(r.id) is not null then
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end;
$function$;
