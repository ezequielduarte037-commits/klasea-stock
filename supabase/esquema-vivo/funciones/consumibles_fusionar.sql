CREATE OR REPLACE FUNCTION public.consumibles_fusionar(p_viejo uuid, p_nuevo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_panol_manager(auth.uid()) then
    raise exception 'Fusionar productos lo pueden hacer admin, Compras y Técnica';
  end if;
  return public.consumibles_fusionar_interno(p_viejo, p_nuevo);
end;
$function$;
