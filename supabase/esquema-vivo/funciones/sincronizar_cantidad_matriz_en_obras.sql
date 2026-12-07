CREATE OR REPLACE FUNCTION public.sincronizar_cantidad_matriz_en_obras(p_material_id uuid, p_modelo text, p_cantidad numeric)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_modelo text := regexp_replace(regexp_replace(upper(trim(coalesce(p_modelo, ''))), '[^A-Z0-9]+', '', 'g'), '^K', '');
  v_actualizadas integer := 0;
begin
  if p_material_id is null or v_modelo = '' or p_cantidad is null or p_cantidad <= 0 then
    return 0;
  end if;

  perform set_config('app.audit_origin', 'matriz_linea', true);
  perform set_config('app.audit_note', format('Cantidad sincronizada desde la matriz %s.', v_modelo), true);

  update public.panol_obra_materiales_snapshot snapshot
     set cantidad = p_cantidad,
         updated_at = now()
   where coalesce(snapshot.requisito_material_id, snapshot.material_id) = p_material_id
     and lower(coalesce(snapshot.source, 'matriz')) = 'matriz'
     and lower(coalesce(snapshot.tipo, 'base')) not in ('addon', 'adicional', 'opcional')
     and public.panol_modelo_de_obra(snapshot.obra_id) = v_modelo
     -- Lo que ya está en el estante o se retiró es stock, no un pedido.
     and lower(coalesce(snapshot.estado, 'pendiente')) not in ('en_panol', 'recibido', 'parcial', 'egresado')
     and lower(coalesce(snapshot.recepcion_estado, '')) not in ('recibido', 'parcial', 'egresado')
     and coalesce(snapshot.cantidad_egresada, 0) = 0
     and snapshot.cantidad is distinct from p_cantidad;

  get diagnostics v_actualizadas = row_count;
  return v_actualizadas;
end;
$function$;
