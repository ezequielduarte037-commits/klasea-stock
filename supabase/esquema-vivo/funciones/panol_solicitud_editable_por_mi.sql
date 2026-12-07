CREATE OR REPLACE FUNCTION public.panol_solicitud_editable_por_mi(p_solicitud_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.panol_solicitudes s
    where s.id = p_solicitud_id
      and s.created_by = auth.uid()
      and s.estado in ('borrador', 'enviada')
  );
$function$;
