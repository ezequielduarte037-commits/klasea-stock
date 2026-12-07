CREATE OR REPLACE FUNCTION public.consumibles_registrar_conteo(p_material_id uuid, p_sede text, p_contado numeric, p_gramos numeric DEFAULT NULL::numeric, p_nota text DEFAULT NULL::text, p_lote uuid DEFAULT NULL::uuid, p_id uuid DEFAULT NULL::uuid)
 RETURNS consumibles_movimientos
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_teorico numeric;
  v_row public.consumibles_movimientos;
begin
  if not public.panol_es_operador_solicitudes(auth.uid()) then
    raise exception 'Sin permiso para contar stock';
  end if;
  if p_contado is null or p_contado < 0 or p_contado in ('NaN', 'Infinity') then
    raise exception 'La cantidad contada tiene que ser un número de cero para arriba';
  end if;
  if p_sede is null or p_sede not in ('Pampa', 'Chubut') then
    raise exception 'Elegí la sede del pañol';
  end if;

  -- Reintento del mismo conteo: devuelve lo que ya se grabó, sin recalcular.
  if p_id is not null then
    select * into v_row from public.consumibles_movimientos where id = p_id;
    if found then
      return v_row;
    end if;
  end if;

  perform pg_advisory_xact_lock(hashtext('consumibles:' || p_material_id::text || ':' || p_sede));

  select s.stock
    into v_teorico
    from public.consumibles_stock s
   where s.material_id = p_material_id
     and s.sede = p_sede;

  insert into public.consumibles_movimientos (
    id, material_id, sede, tipo, cantidad, contado, teorico, gramos, lote, origen, nota
  )
  values (
    coalesce(p_id, gen_random_uuid()), p_material_id, p_sede, 'inventario',
    p_contado - coalesce(v_teorico, 0), p_contado, v_teorico,
    p_gramos, p_lote, 'conteo', nullif(trim(coalesce(p_nota, '')), '')
  )
  returning * into v_row;

  return v_row;
end;
$function$;
