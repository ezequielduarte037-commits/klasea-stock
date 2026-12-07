CREATE OR REPLACE FUNCTION public.tecnica_mi_pin()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object(
    'puede', public.es_tecnica_o_admin(auth.uid()),
    'tiene', exists (select 1 from public.tecnica_pines where profile_id = auth.uid()),
    'actualizado_at', (select actualizado_at from public.tecnica_pines where profile_id = auth.uid())
  );
$function$;
