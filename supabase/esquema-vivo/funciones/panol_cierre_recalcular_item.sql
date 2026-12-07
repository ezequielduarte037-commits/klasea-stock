CREATE OR REPLACE FUNCTION public.panol_cierre_recalcular_item(p_item_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_item public.panol_obra_cierre_items%rowtype;
  v_bruto numeric;
  v_pendiente numeric;
  v_por_devolver numeric;
  v_estado text;
  v_saldo boolean;
  v_clasificado numeric;
begin
  select * into v_item from public.panol_obra_cierre_items where id = p_item_id;
  if not found then return; end if;

  v_por_devolver := greatest(coalesce(v_item.cantidad_sobrante_declarada, 0), 0);

  if v_item.tipo_origen = 'reservado' then
    -- Liberar baja cantidad_reservada. La aclaración documenta sin liberar.
    v_bruto := greatest(coalesce(v_item.cantidad_reservada, 0), 0);
    v_pendiente := round(greatest(v_bruto - coalesce(v_item.cantidad_aclaracion, 0), 0)::numeric, 3);
    v_clasificado := coalesce(v_item.cantidad_utilizada, 0) + coalesce(v_item.cantidad_recibida, 0) + coalesce(v_item.cantidad_aclaracion, 0);
  else
    v_bruto := greatest(
      coalesce(v_item.cantidad_entregada, 0) - coalesce(v_item.cantidad_devuelta_previa, 0),
      0
    );
    -- Sobrante declarado NO cierra el renglón: queda por devolver.
    v_pendiente := round(greatest(
      v_bruto
        - coalesce(v_item.cantidad_utilizada, 0)
        - coalesce(v_item.cantidad_recibida, 0)
        - coalesce(v_item.cantidad_danada, 0)
        - coalesce(v_item.cantidad_aclaracion, 0)
        - coalesce(v_item.cantidad_sobrante_declarada, 0),
      0
    )::numeric, 3);
    v_clasificado := coalesce(v_item.cantidad_utilizada, 0)
                  + coalesce(v_item.cantidad_recibida, 0)
                  + coalesce(v_item.cantidad_danada, 0)
                  + coalesce(v_item.cantidad_aclaracion, 0)
                  + coalesce(v_item.cantidad_sobrante_declarada, 0);
  end if;

  v_saldo := v_clasificado > 0.0001 or v_bruto <= 0.0001;

  if v_pendiente <= 0.0001 and v_por_devolver > 0.0001 then
    -- Clasificado, pero falta la recepción física del sobrante.
    v_estado := 'parcial';
  elsif v_pendiente <= 0.0001 and coalesce(v_item.cantidad_aclaracion, 0) > 0.0001 and v_bruto > 0.0001
     and coalesce(v_item.cantidad_utilizada, 0)
       + coalesce(v_item.cantidad_recibida, 0)
       + coalesce(v_item.cantidad_danada, 0)
       + coalesce(v_item.cantidad_sobrante_declarada, 0) <= 0.0001 then
    v_estado := 'excepcion';
  elsif v_pendiente <= 0.0001 and v_por_devolver <= 0.0001 then
    v_estado := 'resuelto';
  elsif v_clasificado > 0.0001 then
    v_estado := 'parcial';
  else
    v_estado := 'pendiente';
  end if;

  update public.panol_obra_cierre_items
     set cantidad_pendiente = v_pendiente,
         saldo_conocido = v_saldo,
         estado = v_estado
   where id = p_item_id;
end;
$function$;
