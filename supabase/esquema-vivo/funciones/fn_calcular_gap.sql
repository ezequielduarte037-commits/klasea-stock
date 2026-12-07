CREATE OR REPLACE FUNCTION public.fn_calcular_gap()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
  proc_anterior  RECORD;
  proc_siguiente RECORD;
BEGIN
  -- Al completar: buscar si el siguiente ya inició
  IF NEW.estado = 'completado' AND NEW.fecha_fin IS NOT NULL THEN
    SELECT ot.*, ot.proceso_id, p.orden
    INTO proc_siguiente
    FROM obra_timeline ot
    JOIN procesos p ON p.id = ot.proceso_id
    WHERE ot.obra_id = NEW.obra_id
      AND p.orden > (SELECT orden FROM procesos WHERE id = NEW.proceso_id)
      AND ot.fecha_inicio IS NOT NULL
    ORDER BY p.orden
    LIMIT 1;

    IF proc_siguiente.id IS NOT NULL THEN
      INSERT INTO obra_gaps (obra_id, proceso_anterior_id, proceso_siguiente_id, fecha_fin_anterior, fecha_inicio_siguiente)
      VALUES (NEW.obra_id, NEW.proceso_id, proc_siguiente.proceso_id, NEW.fecha_fin, proc_siguiente.fecha_inicio)
      ON CONFLICT (obra_id, proceso_anterior_id, proceso_siguiente_id) DO UPDATE
        SET fecha_fin_anterior      = EXCLUDED.fecha_fin_anterior,
            fecha_inicio_siguiente  = EXCLUDED.fecha_inicio_siguiente;
    END IF;
  END IF;

  -- Al iniciar: buscar el anterior completado
  IF NEW.fecha_inicio IS NOT NULL AND (OLD.fecha_inicio IS NULL OR OLD.fecha_inicio != NEW.fecha_inicio) THEN
    SELECT ot.*, ot.proceso_id, p.orden, ot.fecha_fin
    INTO proc_anterior
    FROM obra_timeline ot
    JOIN procesos p ON p.id = ot.proceso_id
    WHERE ot.obra_id = NEW.obra_id
      AND ot.estado = 'completado'
      AND p.orden < (SELECT orden FROM procesos WHERE id = NEW.proceso_id)
    ORDER BY p.orden DESC
    LIMIT 1;

    IF proc_anterior.id IS NOT NULL AND proc_anterior.fecha_fin IS NOT NULL THEN
      INSERT INTO obra_gaps (obra_id, proceso_anterior_id, proceso_siguiente_id, fecha_fin_anterior, fecha_inicio_siguiente)
      VALUES (NEW.obra_id, proc_anterior.proceso_id, NEW.proceso_id, proc_anterior.fecha_fin, NEW.fecha_inicio)
      ON CONFLICT (obra_id, proceso_anterior_id, proceso_siguiente_id) DO UPDATE
        SET fecha_fin_anterior      = EXCLUDED.fecha_fin_anterior,
            fecha_inicio_siguiente  = EXCLUDED.fecha_inicio_siguiente;
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;
