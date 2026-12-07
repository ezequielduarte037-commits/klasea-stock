CREATE OR REPLACE FUNCTION public.compras_autogenerar_pedidos(p_fecha date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_grupo record;
  v_resultado jsonb;
  v_pedidos integer := 0;
  v_items integer := 0;
  v_sin_materiales integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended('compras-autogenerar', 0));

  for v_grupo in
    select
      p.obra_id,
      p.proveedor,
      array_agg(p.etapa_material_id order by p.etapa_orden, p.material_orden) as material_ids
    from public.v_compras_materiales_pendientes p
    where p.auto_generar
      and p.fecha_compra is not null
      and p.fecha_compra + coalesce(p.dias_gracia, 0) <= p_fecha
    group by p.obra_id, p.proveedor
  loop
    v_resultado := public.compras_crear_pedido_multi_etapa(
      v_grupo.obra_id,
      v_grupo.material_ids,
      v_grupo.proveedor,
      true
    );
    if coalesce((v_resultado ->> 'created')::boolean, false) then
      v_pedidos := v_pedidos + 1;
      v_items := v_items + coalesce((v_resultado ->> 'items')::integer, 0);
    end if;
  end loop;

  select count(*)
  into v_sin_materiales
  from public.v_obra_compra_etapas e
  where e.auto_generar
    and e.estado not in ('completa', 'cancelada')
    and e.fecha_compra is not null
    and e.fecha_compra + coalesce(e.dias_gracia, 0) <= p_fecha
    and not exists (
      select 1
      from public.obra_compra_etapa_materiales m
      where m.obra_compra_etapa_id = e.id
        and coalesce(m.cantidad, 0) > 0
    );

  return jsonb_build_object(
    'pedidos_creados', v_pedidos,
    'items_incluidos', v_items,
    'etapas_vencidas_sin_materiales', v_sin_materiales,
    'fecha_ejecucion', p_fecha
  );
end;
$function$;
