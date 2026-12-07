CREATE OR REPLACE FUNCTION public.panol_verificar_material(p_material_id uuid, p_estado text, p_nota text DEFAULT NULL::text, p_ubicacion text DEFAULT NULL::text, p_ubicacion_obs text DEFAULT NULL::text, p_descripcion text DEFAULT NULL::text, p_problemas text[] DEFAULT '{}'::text[], p_cantidad_contada numeric DEFAULT NULL::numeric, p_cantidad_sistema numeric DEFAULT NULL::numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_nota text := nullif(btrim(coalesce(p_nota, '')), '');
  v_ubicacion text := nullif(btrim(coalesce(p_ubicacion, '')), '');
  v_descripcion text := nullif(btrim(coalesce(p_descripcion, '')), '');
  v_problemas text[] := coalesce(p_problemas, '{}');
  v_valid text[] := array['ubicacion','cantidad','descripcion','codigo','foto','duplicado','no_existe','otro'];
  v_item text;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if p_estado not in ('pendiente', 'ok', 'problema') then
    raise exception 'Estado de verificacion invalido: %', p_estado;
  end if;

  if p_estado = 'problema' then
    if array_length(v_problemas, 1) is null then
      raise exception 'Elegi al menos un tipo de problema';
    end if;
    foreach v_item in array v_problemas loop
      if not (v_item = any(v_valid)) then
        raise exception 'Tipo de problema invalido: %', v_item;
      end if;
    end loop;
    -- "Otro" sin explicacion es exactamente el caso que esto viene a evitar.
    if 'otro' = any(v_problemas) and v_nota is null then
      raise exception 'Si elegis "Otro" hay que escribir que pasa';
    end if;
  else
    v_problemas := '{}';
  end if;

  -- Sin updated_at: panol_materiales no tiene esa columna. La marca de tiempo
  -- de la revision es verificado_at.
  update public.panol_materiales
     set descripcion = coalesce(v_descripcion, descripcion),
         ubicacion = coalesce(v_ubicacion, ubicacion),
         ubicacion_obs = case
           when p_ubicacion_obs is null then ubicacion_obs
           else nullif(btrim(p_ubicacion_obs), '')
         end,
         verificacion_estado = p_estado,
         verificacion_problemas = v_problemas,
         verificacion_nota = case when p_estado = 'pendiente' then null else v_nota end,
         verificado_at = case when p_estado = 'pendiente' then null else now() end,
         verificado_por = case when p_estado = 'pendiente' then null else v_uid end
   where id = p_material_id;

  if not found then
    raise exception 'Producto inexistente';
  end if;

  if p_estado <> 'pendiente' then
    insert into public.panol_material_verificaciones (
      material_id, estado, nota, problemas, ubicacion, descripcion,
      cantidad_contada, cantidad_sistema, verificado_por
    )
    select
      p_material_id, p_estado, v_nota, v_problemas, m.ubicacion, m.descripcion,
      p_cantidad_contada, p_cantidad_sistema, v_uid
      from public.panol_materiales m
     where m.id = p_material_id;
  end if;
end;
$function$;
