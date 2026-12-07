CREATE OR REPLACE FUNCTION public.fn_crear_checks_proceso(p_obra_id uuid, p_proceso_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
DECLARE
  step    RECORD;
  creados integer := 0;
BEGIN
  -- Solo crear si no existen ya checks para esta obra+proceso
  IF EXISTS (
    SELECT 1 FROM obra_proceso_checks
    WHERE obra_id = p_obra_id AND proceso_id = p_proceso_id
  ) THEN
    RETURN 0;
  END IF;

  FOR step IN
    SELECT id, texto, orden FROM proceso_steps_template
    WHERE proceso_id = p_proceso_id AND activo = true
    ORDER BY orden
  LOOP
    INSERT INTO obra_proceso_checks (obra_id, proceso_id, step_id, texto)
    VALUES (p_obra_id, p_proceso_id, step.id, step.texto);
    creados := creados + 1;
  END LOOP;

  RETURN creados;
END;
$function$;
