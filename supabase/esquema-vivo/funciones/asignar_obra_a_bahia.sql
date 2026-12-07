CREATE OR REPLACE FUNCTION public.asignar_obra_a_bahia(p_obra_id uuid, p_bahia text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_bahia is not null and btrim(p_bahia) = '' then p_bahia := null; end if;
  if p_bahia is not null then
    update public.produccion_obras set bahia_pampa = null
     where bahia_pampa = p_bahia and id <> p_obra_id;
  end if;
  update public.produccion_obras set bahia_pampa = p_bahia where id = p_obra_id;
end; $function$;
