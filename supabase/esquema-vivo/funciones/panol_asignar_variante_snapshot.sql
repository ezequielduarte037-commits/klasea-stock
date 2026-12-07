CREATE OR REPLACE FUNCTION public.panol_asignar_variante_snapshot(p_snapshot_id uuid, p_variante text DEFAULT NULL::text)
 RETURNS panol_obra_materiales_snapshot
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_row public.panol_obra_materiales_snapshot%rowtype;
begin
  if v_uid is null then
    raise exception 'No autenticado';
  end if;

  if not (public.is_panol_manager(v_uid) or public.is_panol_viewer(v_uid)) then
    raise exception 'Sin permisos para asignar variante de obra';
  end if;

  perform set_config('app.audit_origin', 'variante_obra', true);
  perform set_config('app.audit_note', 'Asignacion de variante de obra', true);

  update public.panol_obra_materiales_snapshot
     set variante = nullif(btrim(coalesce(p_variante, '')), ''),
         updated_at = now()
   where id = p_snapshot_id
   returning * into v_row;

  if not found then
    raise exception 'Item de obra no encontrado';
  end if;

  return v_row;
end;
$function$;
