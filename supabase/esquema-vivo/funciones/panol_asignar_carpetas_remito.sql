CREATE OR REPLACE FUNCTION public.panol_asignar_carpetas_remito(p_comprobante_id uuid, p_carpetas text[] DEFAULT ARRAY[]::text[])
 RETURNS TABLE(carpeta text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_normalizadas text[];
begin
  if not public.puede_operar_scanner_panol(auth.uid()) then
    raise exception 'No tenes permiso para clasificar remitos.' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.panol_comprobantes c
    where c.id = p_comprobante_id
      and c.origen_carga = 'scanner_panol'
  ) then
    raise exception 'El remito no existe o no pertenece al scanner.' using errcode = 'P0002';
  end if;

  with limpias as (
    -- Las barras se vuelven espacio -una carpeta propia es un solo nivel-, los
    -- espacios de mas se juntan y se corta a lo que entra en la columna.
    select distinct
      btrim(left(btrim(regexp_replace(regexp_replace(pedida, '[\\/]+', ' ', 'g'), '\s+', ' ', 'g')), 60)) as nombre
    from unnest(coalesce(p_carpetas, array[]::text[])) as pedida
  ),
  -- Si ya existe con otras mayusculas, gana la que existe.
  resueltas as (
    select coalesce(
      (select cc.carpeta
       from public.panol_comprobante_carpetas cc
       where lower(cc.carpeta) = lower(limpias.nombre)
       order by cc.created_at
       limit 1),
      limpias.nombre
    ) as nombre
    from limpias
    where btrim(limpias.nombre) <> ''
  )
  select coalesce(array_agg(distinct resueltas.nombre), array[]::text[])
  into v_normalizadas
  from resueltas;

  delete from public.panol_comprobante_carpetas cc
  where cc.comprobante_id = p_comprobante_id;

  insert into public.panol_comprobante_carpetas (comprobante_id, carpeta, created_by)
  select p_comprobante_id, elegida.nombre, auth.uid()
  from unnest(v_normalizadas) as elegida(nombre)
  on conflict (comprobante_id, carpeta) do nothing;

  update public.panol_comprobantes c
  set updated_at = now()
  where c.id = p_comprobante_id;

  return query
  select cc.carpeta
  from public.panol_comprobante_carpetas cc
  where cc.comprobante_id = p_comprobante_id
  order by cc.carpeta;
end;
$function$;
