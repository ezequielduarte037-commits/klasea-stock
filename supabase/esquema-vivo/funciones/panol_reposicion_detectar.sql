CREATE OR REPLACE FUNCTION public.panol_reposicion_detectar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_obra uuid;
  v_cantidad numeric;
  v_destino text;
begin
  if tg_op = 'INSERT' then
    v_cantidad := new.cantidad;
    if new.source in ('egreso_producto', 'transferencia_egreso') then
      v_obra := new.obra_id;
    elsif new.source = 'historial_retiro_parcial' then
      -- panol_egresar_obra_materiales descuenta el renglón y escribe el
      -- historial con el mismo now(): ese renglón es el de la obra que lo tenía.
      -- obra_origen_id no sirve solo: en material ya reasignado guarda la
      -- primera obra, no la última.
      select s.obra_id into v_obra
        from public.panol_obra_materiales_snapshot s
       where s.id <> new.id
         and s.material_id = new.material_id
         and s.updated_at = new.egreso_at
         and s.source <> 'historial_retiro_parcial'
         and s.stock_sede is not distinct from new.stock_sede
       order by (s.obra_id is not distinct from new.obra_origen_id) desc
       limit 1;
      v_obra := coalesce(v_obra, new.obra_origen_id);
    else
      return new;
    end if;
  else
    if old.estado = 'egresado' then return new; end if;
    v_obra := old.obra_id;
    v_cantidad := coalesce(new.cantidad_egresada, 0) - coalesce(old.cantidad_egresada, 0);
    if v_cantidad <= 0 then v_cantidad := new.cantidad; end if;
  end if;

  if v_obra is null or v_obra = new.egreso_destino_obra_id then return new; end if;

  select codigo into v_destino from public.produccion_obras where id = new.egreso_destino_obra_id;
  perform public.panol_reposicion_avisar(
    v_obra, new.id, new.descripcion, v_cantidad,
    coalesce(v_destino, new.sector_destino), new.retirado_por
  );
  return new;
exception when others then
  -- El aviso es un extra: un error acá nunca puede frenar un egreso.
  raise warning 'panol_reposicion_detectar (%): %', new.id, sqlerrm;
  return new;
end;
$function$;
