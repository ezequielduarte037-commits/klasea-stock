CREATE OR REPLACE FUNCTION public.trg_sincronizar_cantidad_matriz_en_obras()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Sólo la fila estándar del BOM define la cantidad de las obras. Quitar un
  -- ítem de la matriz no borra snapshots históricos automáticamente.
  if tg_op = 'DELETE' then
    return old;
  end if;

  if coalesce(new.variante, 'standard') <> 'standard' then
    return new;
  end if;

  perform public.sincronizar_cantidad_matriz_en_obras(
    new.material_id,
    new.modelo,
    new.cantidad
  );
  return new;
end;
$function$;
