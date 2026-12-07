CREATE OR REPLACE FUNCTION public.fn_evaluar_alertas(p_obra_id uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
DECLARE
  rec            RECORD;
  tolerancia     numeric;
  alertas_gen    integer := 0;
  prom_dias      numeric;
  dias_sin_mover integer;
BEGIN
  SELECT (valor::numeric / 100) INTO tolerancia
  FROM sistema_config WHERE clave = 'alerta_tolerancia_pct';
  tolerancia := COALESCE(tolerancia, 0.20);

  -- 1) DEMORA EN PROCESO EN CURSO
  FOR rec IN
    SELECT ot.id, ot.obra_id, ot.proceso_id, ot.fecha_inicio,
           p.nombre AS proc_nombre, p.dias_esperados, p.genera_alertas,
           o.codigo AS obra_codigo
    FROM obra_timeline ot
    JOIN procesos p ON p.id = ot.proceso_id
    JOIN produccion_obras o ON o.id = ot.obra_id
    WHERE ot.estado = 'en_curso'
      AND p.genera_alertas = true
      AND o.estado = 'activa'
      AND (p_obra_id IS NULL OR ot.obra_id = p_obra_id)
  LOOP
    prom_dias := (
      SELECT AVG(dias_reales) FROM obra_timeline
      WHERE proceso_id = rec.proceso_id
        AND estado = 'completado'
        AND dias_reales IS NOT NULL
    );
    prom_dias := COALESCE(prom_dias, rec.dias_esperados);

    IF prom_dias IS NOT NULL THEN
      dias_sin_mover := CURRENT_DATE - rec.fecha_inicio;
      IF dias_sin_mover > prom_dias * (1 + tolerancia) THEN
        INSERT INTO alertas (obra_id, proceso_id, tipo, gravedad, mensaje, dias_reales, dias_esperados)
        VALUES (
          rec.obra_id,
          rec.proceso_id,
          'demora_proceso',
          CASE WHEN dias_sin_mover > prom_dias * 1.5 THEN 'critical' ELSE 'warning' END,
          FORMAT('%s · %s: %s días en curso (promedio: %s días)',
            rec.obra_codigo, rec.proc_nombre,
            dias_sin_mover, ROUND(prom_dias)),
          dias_sin_mover,
          prom_dias
        )
        ON CONFLICT DO NOTHING;
        alertas_gen := alertas_gen + 1;
      END IF;
    END IF;
  END LOOP;

  -- 2) OBRA DETENIDA (sin proceso activo)
  FOR rec IN
    SELECT o.id AS obra_id, o.codigo,
           MAX(ot.fecha_fin) AS ultimo_fin
    FROM produccion_obras o
    JOIN obra_timeline ot ON ot.obra_id = o.id
    WHERE o.estado = 'activa'
      AND (p_obra_id IS NULL OR o.id = p_obra_id)
    GROUP BY o.id, o.codigo
    HAVING NOT EXISTS (
      SELECT 1 FROM obra_timeline
      WHERE obra_id = o.id AND estado = 'en_curso'
    )
  LOOP
    IF rec.ultimo_fin IS NOT NULL THEN
      dias_sin_mover := CURRENT_DATE - rec.ultimo_fin;
      IF dias_sin_mover >= 3 THEN
        INSERT INTO alertas (obra_id, tipo, gravedad, mensaje, dias_reales)
        VALUES (
          rec.obra_id,
          'proceso_detenido',
          CASE WHEN dias_sin_mover >= 7 THEN 'critical' ELSE 'warning' END,
          FORMAT('%s: sin proceso activo hace %s días', rec.codigo, dias_sin_mover),
          dias_sin_mover
        )
        ON CONFLICT DO NOTHING;
        alertas_gen := alertas_gen + 1;
      END IF;
    END IF;
  END LOOP;

  RETURN alertas_gen;
END;
$function$;
