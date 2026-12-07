CREATE OR REPLACE FUNCTION public.panol_cierre_registrar_evento(p_cierre_id uuid, p_tipo text, p_detalle jsonb DEFAULT NULL::jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.panol_obra_cierre_eventos (cierre_id, tipo, detalle, usuario_id)
  values (p_cierre_id, p_tipo, p_detalle, auth.uid());
end;
$function$;
