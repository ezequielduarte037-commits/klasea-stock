CREATE OR REPLACE FUNCTION public.produccion_material_sincronizar_compras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_linea_anterior uuid;
  v_linea_nueva uuid;
begin
  if tg_op = 'DELETE' then
    select lp.linea_id
      into v_linea_anterior
      from public.linea_procesos lp
     where lp.id = old.linea_proceso_id;

    perform public.produccion_reconciliar_material_compras(
      v_linea_anterior,
      old.material_id
    );

    return old;
  end if;

  if tg_op = 'INSERT' then
    select lp.linea_id
      into v_linea_nueva
      from public.linea_procesos lp
     where lp.id = new.linea_proceso_id;

    perform public.produccion_reconciliar_material_compras(
      v_linea_nueva,
      new.material_id
    );
    return new;
  end if;

  -- UPDATE: al consultar la línea anterior, la fila ya contiene sus valores
  -- nuevos; por eso una reconciliación limpia el origen y carga el destino
  -- cuando ambos pertenecen a la misma línea.
  select lp.linea_id
    into v_linea_anterior
    from public.linea_procesos lp
   where lp.id = old.linea_proceso_id;

  perform public.produccion_reconciliar_material_compras(
    v_linea_anterior,
    old.material_id
  );

  select lp.linea_id
    into v_linea_nueva
    from public.linea_procesos lp
   where lp.id = new.linea_proceso_id;

  if v_linea_nueva is distinct from v_linea_anterior
     or new.material_id is distinct from old.material_id
  then
    perform public.produccion_reconciliar_material_compras(
      v_linea_nueva,
      new.material_id
    );
  end if;

  return new;
end;
$function$;
