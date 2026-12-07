CREATE OR REPLACE FUNCTION public.panol_devolucion_nota(p_devolucion_id uuid, p_texto text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_estado text;
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if p_texto is null or btrim(p_texto) = '' then
    raise exception 'La nota no puede estar vacia';
  end if;

  select estado into v_estado from public.panol_devoluciones where id = p_devolucion_id;
  if not found then
    raise exception 'Devolucion inexistente';
  end if;

  insert into public.panol_devoluciones_notas (devolucion_id, texto, estado_en_ese_momento, autor_id)
  values (p_devolucion_id, btrim(p_texto), v_estado, v_uid)
  returning id into v_id;

  -- Que una devolucion tenga movimiento la saca de "abandonada" en el panel.
  update public.panol_devoluciones set updated_at = now() where id = p_devolucion_id;

  return v_id;
end;
$function$;
