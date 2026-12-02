begin;

-- Usa el mismo alta/vínculo con los mismos permisos. La ficha, la foto de
-- galería y el vínculo de los movimientos se confirman en una transacción.
create or replace function public.panol_resolver_producto_con_foto(
  p_ids uuid[], p_material_id uuid, p_ficha jsonb, p_categoria_id uuid, p_foto_path text
) returns uuid language plpgsql security invoker set search_path = public as $$
declare
  v_material uuid;
  v_url text;
  v_issuer text := auth.jwt()->>'iss';
begin
  if not public.panol_puede_confirmar_ficha() then
    raise exception 'La propuesta debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  perform id from public.panol_obra_materiales_snapshot where id = any(p_ids) order by id for update;
  if p_foto_path is null or p_foto_path !~ '^propuestas/[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}[.](jpg|png|webp)$'
     or not exists (select 1 from public.panol_obra_materiales_snapshot
                    where id = any(p_ids) and propuesta_ficha->>'foto_path' = p_foto_path)
     or not exists (select 1 from storage.objects where bucket_id='panol-materiales' and name=p_foto_path) then
    raise exception 'No se encontró la foto adjunta a esta propuesta.';
  end if;
  if v_issuer is null or v_issuer !~ '^https?://[^/]+/auth/v1/?$' then
    raise exception 'No se pudo determinar la dirección de la foto.';
  end if;
  v_url := regexp_replace(v_issuer, '/auth/v1/?$', '') || '/storage/v1/object/public/panol-materiales/' || p_foto_path;

  -- Dos propuestas distintas pueden agregar fotos al mismo material existente.
  if p_material_id is not null then
    perform id from public.panol_materiales where id=p_material_id for update;
  end if;
  v_material := public.panol_resolver_producto_propuesto(p_ids,p_material_id,p_ficha,p_categoria_id);
  insert into public.panol_material_imagenes(material_id,url,nombre)
    select v_material,v_url,'Foto de Pañol'
    where not exists (select 1 from public.panol_material_imagenes where material_id=v_material and url=v_url);
  update public.panol_materiales set imagen_url=v_url
    where id=v_material and nullif(btrim(imagen_url),'') is null;
  return v_material;
end;
$$;
revoke all on function public.panol_resolver_producto_con_foto(uuid[],uuid,jsonb,uuid,text) from public, anon;
grant execute on function public.panol_resolver_producto_con_foto(uuid[],uuid,jsonb,uuid,text) to authenticated;
notify pgrst,'reload schema';

commit;
