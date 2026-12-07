CREATE OR REPLACE FUNCTION public.torneria_items_estampar_compra()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.compra_estado is distinct from old.compra_estado then
    case new.compra_estado
      when 'pendiente_solicitud' then
        new.solicitado_at := null; new.comprado_at := null; new.recibido_astillero_at := null;
      when 'solicitado' then new.solicitado_at := coalesce(new.solicitado_at, now());
      when 'comprado' then
        new.solicitado_at := coalesce(new.solicitado_at, now()); new.comprado_at := coalesce(new.comprado_at, now());
      when 'recibido_astillero' then
        if new.compra_estado_sin_panol is null then new.solicitado_at := coalesce(new.solicitado_at, now()); end if;
        new.recibido_astillero_at := coalesce(new.recibido_astillero_at, now());
      else null;
    end case;
  end if;
  return new;
end;
$function$;
