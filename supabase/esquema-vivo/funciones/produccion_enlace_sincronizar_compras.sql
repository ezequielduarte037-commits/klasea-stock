CREATE OR REPLACE FUNCTION public.produccion_enlace_sincronizar_compras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_proceso_id uuid;
  v_linea_id uuid;
  v_material record;
begin
  if tg_op = 'DELETE' then
    v_proceso_id := old.linea_proceso_id;
  else
    v_proceso_id := new.linea_proceso_id;
  end if;

  select lp.linea_id
    into v_linea_id
    from public.linea_procesos lp
   where lp.id = v_proceso_id;

  for v_material in
    select distinct lpm.material_id
      from public.linea_proceso_materiales lpm
     where lpm.linea_proceso_id = v_proceso_id
  loop
    perform public.produccion_reconciliar_material_compras(
      v_linea_id,
      v_material.material_id
    );
  end loop;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;
