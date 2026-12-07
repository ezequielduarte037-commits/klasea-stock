CREATE OR REPLACE FUNCTION public.panol_cambiar_estado_snapshot(p_snapshot_id uuid, p_estado text, p_nota text DEFAULT NULL::text, p_retirado_por text DEFAULT NULL::text)
 RETURNS panol_obra_materiales_snapshot
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_row public.panol_obra_materiales_snapshot%rowtype;
  v_retirado text := nullif(btrim(coalesce(p_retirado_por, '')), '');
  v_previo text;
begin
  if v_uid is null then
    raise exception 'No autenticado';
  end if;

  if not (public.is_panol_manager(v_uid) or public.is_panol_viewer(v_uid)) then
    raise exception 'Sin permisos para regularizar materiales de obra';
  end if;

  if p_estado not in ('pendiente','pedido','comprado','en_panol','egresado') then
    raise exception 'Estado invalido: %', p_estado;
  end if;

  select estado into v_previo
    from public.panol_obra_materiales_snapshot
   where id = p_snapshot_id;
  if not found then
    raise exception 'Renglon de obra inexistente';
  end if;

  -- Solo se exige la persona cuando el renglon PASA a egresado. Editar la nota
  -- de algo ya egresado no tiene por que volver a pedirla.
  if p_estado = 'egresado' and v_previo is distinct from 'egresado' and v_retirado is null then
    raise exception 'Para marcar como egresado hay que indicar quien lo retiro';
  end if;

  perform set_config('app.audit_origin', 'regularizacion_obra', true);
  perform set_config('app.audit_note', coalesce(p_nota, ''), true);

  update public.panol_obra_materiales_snapshot
     set estado = p_estado,
         recepcion_estado = case
           when p_estado = 'en_panol' then coalesce(recepcion_estado, 'recibido')
           when p_estado in ('pendiente','pedido','comprado') then null
           else recepcion_estado
         end,
         recepcion_nota = case
           when p_estado = 'en_panol' and nullif(p_nota, '') is not null then p_nota
           else recepcion_nota
         end,
         recepcion_updated_at = case
           when p_estado = 'en_panol' then now()
           else recepcion_updated_at
         end,
         egreso_at = case
           when p_estado = 'egresado' then coalesce(egreso_at, now())
           when estado = 'egresado' and p_estado <> 'egresado' then null
           else egreso_at
         end,
         egreso_por = case
           when p_estado = 'egresado' then coalesce(egreso_por, v_uid)
           when estado = 'egresado' and p_estado <> 'egresado' then null
           else egreso_por
         end,
         egreso_nota = case
           when p_estado = 'egresado' then coalesce(nullif(p_nota, ''), egreso_nota)
           when estado = 'egresado' and p_estado <> 'egresado' then null
           else egreso_nota
         end,
         retirado_por = case
           when p_estado = 'egresado' then coalesce(v_retirado, retirado_por)
           when estado = 'egresado' and p_estado <> 'egresado' then null
           else retirado_por
         end,
         -- Volver atras limpia la marca: si el renglon deja de estar egresado,
         -- no hay regularizacion que contar.
         es_regularizacion = case
           when p_estado = 'egresado' then true
           else false
         end,
         updated_at = now()
   where id = p_snapshot_id
  returning * into v_row;

  return v_row;
end;
$function$;
