CREATE OR REPLACE FUNCTION public.registrar_movimiento(p_material_id uuid, p_delta integer, p_usuario text, p_entregado_por text, p_obra text, p_proveedor text, p_obs text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare
  v_nuevo_stock int;
  v_tipo text;
  v_persona_id uuid;
  v_entregado_id uuid;
begin
  v_tipo := case
    when p_delta > 0 then 'INGRESO'
    when p_delta < 0 then 'EGRESO'
    else 'AJUSTE'
  end;

  -- Alta automática (si no existe, la crea)
  v_persona_id := public.ensure_persona(p_usuario);
  v_entregado_id := public.ensure_persona(p_entregado_por);

  -- Actualizar stock y obtener el nuevo
  update public.materiales
  set stock_actual = stock_actual + p_delta,
      updated_at = now()
  where id = p_material_id
  returning stock_actual into v_nuevo_stock;

  -- Bloqueo anti stock negativo
  if v_nuevo_stock < 0 then
    raise exception 'Stock no puede quedar negativo. Nuevo stock: %', v_nuevo_stock;
  end if;

  insert into public.movimientos(
    material_id, delta, tipo,
    usuario, entregado_por,
    persona_id, entregado_por_id,
    obra, proveedor, observacion
  )
  values (
    p_material_id, p_delta, v_tipo,
    trim(p_usuario), trim(p_entregado_por),
    v_persona_id, v_entregado_id,
    nullif(trim(p_obra), ''),
    nullif(trim(p_proveedor), ''),
    nullif(trim(p_obs), '')
  );
end;
$function$;
