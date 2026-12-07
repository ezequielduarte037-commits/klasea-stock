CREATE OR REPLACE FUNCTION public.retiro_tarjeta_obligatoria()
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
  select now() >= timestamptz '2026-11-19 00:00:00-03';
$function$;
