CREATE OR REPLACE FUNCTION public.panol_materiales_panol_solo_consumibles()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.es_consumible is true then
    return new;
  end if;
  -- En un UPDATE sólo importa sacarle la marca a un consumible.
  if tg_op = 'UPDATE' and old.es_consumible is not true then
    return new;
  end if;
  if exists (
    select 1
      from public.profiles p
     where p.id = auth.uid()
       and lower(coalesce(p.role::text, '')) = 'panol'
       and not coalesce(p.is_admin, false)
  ) then
    if tg_op = 'UPDATE' then
      raise exception 'Pañol no puede sacarle la marca de consumible a un producto. Pedíselo a Técnica.'
        using errcode = '42501';
    end if;
    raise exception 'Pañol no da de alta productos de los barcos. Ingresalo sin ficha: Técnica lo crea o lo vincula desde Productos a crear.'
      using errcode = '42501';
  end if;
  return new;
end;
$function$;
