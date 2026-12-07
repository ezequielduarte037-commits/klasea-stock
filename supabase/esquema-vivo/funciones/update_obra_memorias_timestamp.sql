CREATE OR REPLACE FUNCTION public.update_obra_memorias_timestamp()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$function$;
