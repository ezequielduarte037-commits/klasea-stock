CREATE OR REPLACE FUNCTION public.consumibles_config_touch()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_lista numeric;
  v_precio_cambio boolean := false;
begin
  if tg_op = 'INSERT' then
    if not new.precio_revision_pendiente then
      new.factor_precio_lista := coalesce(new.factor_precio_lista,new.factor_compra,1);
    end if;
  else
    if new.precio_revision_pendiente and old.costo_lista_item_id is not null and (
      new.costo_unitario_ars is distinct from old.costo_unitario_ars or
      new.costo_lista_item_id is distinct from old.costo_lista_item_id or
      new.factor_precio_lista is distinct from old.factor_precio_lista
    ) then
      raise exception 'Precio pendiente de confirmar: indicá qué presentación cubre la lista antes de cambiar el costo';
    end if;
    v_precio_cambio := new.factor_precio_lista is distinct from old.factor_precio_lista
      or (old.precio_revision_pendiente and not new.precio_revision_pendiente);
    if new.factor_compra is distinct from old.factor_compra
      and not v_precio_cambio
      and new.costo_lista_item_id is not distinct from old.costo_lista_item_id then
      -- Incluye el caso de un cliente viejo que vacía el factor y manda costo null.
      new.costo_unitario_ars := old.costo_unitario_ars;
    end if;
    -- Alta vinculada desde un cliente anterior, que no envía la base de precio.
    if old.costo_lista_item_id is null and new.costo_lista_item_id is not null
      and new.factor_precio_lista is not distinct from old.factor_precio_lista
      and not new.precio_revision_pendiente then
      new.factor_precio_lista := coalesce(new.factor_compra,1);
    end if;
  end if;
  if not new.precio_revision_pendiente and not coalesce(new.factor_precio_lista > 0,false) then
    raise exception 'Indicá cuántas unidades de entrega cubre el precio de lista';
  end if;
  if new.costo_lista_item_id is not null and not new.precio_revision_pendiente then
    select costo_ars into v_lista from public.consumibles_lista_items where id = new.costo_lista_item_id;
    if v_lista is not null and (v_precio_cambio or
      (tg_op = 'UPDATE' and new.costo_unitario_ars is distinct from old.costo_unitario_ars
        and new.factor_precio_lista is distinct from coalesce(new.factor_compra,1)
        and abs(new.costo_unitario_ars - round(v_lista / coalesce(new.factor_compra,1),4)) < 0.0001)) then
      new.costo_unitario_ars := round(v_lista / new.factor_precio_lista,4);
    end if;
  end if;
  if tg_op = 'INSERT' or new.costo_unitario_ars is distinct from old.costo_unitario_ars then
    new.costo_actualizado_at := now();
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$function$;
