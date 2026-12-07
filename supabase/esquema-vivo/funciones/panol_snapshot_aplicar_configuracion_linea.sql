CREATE OR REPLACE FUNCTION public.panol_snapshot_aplicar_configuracion_linea()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_requisito uuid := coalesce(new.requisito_material_id, new.material_id);
  v_modelo text;
  v_config record;
begin
  if v_requisito is null
     or lower(coalesce(new.source, 'matriz')) <> 'matriz'
     or coalesce(new.es_adicional, false) then
    return new;
  end if;

  new.requisito_material_id := v_requisito;
  v_modelo := public.panol_modelo_de_obra(new.obra_id);

  select producto_predeterminado_id, especificaciones_defecto
    into v_config
    from public.panol_material_modelo
   where material_id = v_requisito
     and regexp_replace(regexp_replace(upper(modelo), '[^A-Z0-9]+', '', 'g'), '^K', '') = v_modelo
     and coalesce(variante, 'standard') = 'standard'
   order by id
   limit 1;

  if found then
    if v_config.producto_predeterminado_id is not null
       and (new.material_id is null or new.material_id = v_requisito) then
      new.material_id := v_config.producto_predeterminado_id;
      new.producto_asignado_at := coalesce(new.producto_asignado_at, now());
      new.producto_asignacion_origen := coalesce(new.producto_asignacion_origen, 'matriz_linea');
    end if;
    if coalesce(new.especificaciones, '{}'::jsonb) = '{}'::jsonb then
      new.especificaciones := coalesce(v_config.especificaciones_defecto, '{}'::jsonb);
      new.especificaciones_origen := case
        when new.especificaciones <> '{}'::jsonb then 'matriz_linea'
        else new.especificaciones_origen
      end;
    end if;
  end if;
  return new;
end;
$function$;
