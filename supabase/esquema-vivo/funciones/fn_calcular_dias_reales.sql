CREATE OR REPLACE FUNCTION public.fn_calcular_dias_reales()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  IF NEW.estado = 'completado' AND NEW.fecha_fin IS NOT NULL AND NEW.fecha_inicio IS NOT NULL THEN
    NEW.dias_reales := NEW.fecha_fin - NEW.fecha_inicio;
  END IF;
  RETURN NEW;
END;
$function$;
