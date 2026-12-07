CREATE OR REPLACE FUNCTION public.panol_materiales_sellar_sin_precio()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_cambio boolean;
begin
  new.sin_precio_motivo := nullif(trim(coalesce(new.sin_precio_motivo, '')), '');
  -- En un INSERT no hay fila vieja con la que comparar.
  if tg_op = 'INSERT' then
    v_cambio := new.sin_precio_motivo is not null;
  else
    v_cambio := new.sin_precio_motivo is distinct from old.sin_precio_motivo;
  end if;

  if v_cambio then
    if new.sin_precio_motivo is null then
      new.sin_precio_at := null;
      new.sin_precio_por := null;
    else
      new.sin_precio_at := now();
      new.sin_precio_por := auth.uid();
    end if;
  end if;
  return new;
end;
$function$;
