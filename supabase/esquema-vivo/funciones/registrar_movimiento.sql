CREATE OR REPLACE FUNCTION public.registrar_movimiento(p_material_id uuid, p_delta integer, p_usuario text DEFAULT NULL::text, p_entregado_por text DEFAULT NULL::text, p_obra text DEFAULT NULL::text, p_proveedor text DEFAULT NULL::text, p_obs text DEFAULT NULL::text, p_recibe text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_nuevo integer;
  v_nombre text;
begin
  if p_material_id is null then
    raise exception 'Falta el material';
  end if;
  if coalesce(p_delta, 0) = 0 then
    raise exception 'La cantidad tiene que ser distinta de cero';
  end if;

  update public.materiales
     set stock_actual = coalesce(stock_actual, 0) + p_delta,
         updated_at = now()
   where id = p_material_id
  returning stock_actual, nombre into v_nuevo, v_nombre;

  if not found then
    raise exception 'Material no encontrado';
  end if;
  if v_nuevo < 0 then
    raise exception 'No alcanza el stock de "%": quedaría en %', v_nombre, v_nuevo
      using hint = 'stock_negativo';
  end if;

  insert into public.movimientos (material_id, delta, usuario, entregado_por, obra, proveedor, recibe, obs)
  values (
    p_material_id,
    p_delta,
    nullif(btrim(p_usuario), ''),
    nullif(btrim(p_entregado_por), ''),
    nullif(btrim(p_obra), ''),
    nullif(btrim(p_proveedor), ''),
    nullif(btrim(p_recibe), ''),
    nullif(btrim(p_obs), '')
  );
end;
$function$;
