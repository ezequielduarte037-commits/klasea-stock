CREATE OR REPLACE FUNCTION public.panol_cierre_asignar_responsable(p_cierre_id uuid, p_responsable_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cierre public.panol_obra_cierres%rowtype;
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not public.panol_cierre_puede_operar(v_uid) then
    raise exception 'Sin permiso para asignar responsable';
  end if;
  select * into v_cierre from public.panol_obra_cierres where id = p_cierre_id;
  if not found then raise exception 'No se encontró la revisión'; end if;
  if v_cierre.estado = 'conciliada' then
    raise exception 'La revisión ya está conciliada';
  end if;
  update public.panol_obra_cierres
     set responsable_id = p_responsable_id,
         estado = case when estado = 'pendiente' and p_responsable_id is not null then 'en_revision' else estado end
   where id = p_cierre_id;
  perform public.panol_cierre_registrar_evento(
    p_cierre_id, 'responsable',
    jsonb_build_object('responsable_id', p_responsable_id)
  );
end;
$function$;
