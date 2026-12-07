CREATE OR REPLACE FUNCTION public.asignar_obra_a_puesto(p_obra_id uuid, p_puesto text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_puesto is not null and btrim(p_puesto) = '' then p_puesto := null; end if;
  if p_puesto is not null then
    update public.produccion_obras set puesto_mapa = null
     where puesto_mapa = p_puesto and id <> p_obra_id;
  end if;
  update public.produccion_obras set puesto_mapa = p_puesto where id = p_obra_id;
end; $function$;
