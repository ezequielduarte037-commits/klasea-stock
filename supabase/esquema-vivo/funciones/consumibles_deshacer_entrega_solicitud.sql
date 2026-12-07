CREATE OR REPLACE FUNCTION public.consumibles_deshacer_entrega_solicitud(p_solicitud_id uuid, p_motivo text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_sol record;
  v_motivo text := coalesce(nullif(btrim(coalesce(p_motivo, '')), ''), 'Entrega deshecha');
  v_n int := 0;
begin
  if not public.panol_es_operador_solicitudes(auth.uid()) then
    raise exception 'Sin permiso para deshacer entregas';
  end if;

  select * into v_sol from public.panol_solicitudes where id = p_solicitud_id for update;
  if not found then
    raise exception 'Solicitud inexistente';
  end if;
  if v_sol.estado <> 'entregado' then
    return jsonb_build_object('ok', true, 'no_estaba_entregada', true);
  end if;

  -- Entregada por el circuito viejo: lo deshace su propia función (revierte el
  -- ledger de obra y, por el espejo, anula los retiros copiados).
  if exists (
    select 1 from public.panol_obra_materiales_snapshot s
     where s.panol_solicitud_id = v_sol.id
       and s.source in ('egreso_solicitud', 'solicitud_consumible_retiro')
       and lower(coalesce(s.notas, '') || ' ' || coalesce(s.egreso_nota, '')) not like '%[anulado]%'
  ) then
    perform public.panol_anular_retiro_solicitud(v_sol.id);
  end if;

  update public.consumibles_movimientos
     set anulado_at = now(), anulado_motivo = v_motivo
   where solicitud_id = v_sol.id
     and origen = 'solicitud'
     and anulado_at is null;
  get diagnostics v_n = row_count;

  update public.panol_solicitudes
     set estado = 'listo',
         retirado_por_id = null, retirado_por_nombre = null, retirado_por_dni = null,
         retirado_metodo = null, retirado_nfc_uid = null, retirado_at = null,
         updated_at = now()
   where id = v_sol.id;

  return jsonb_build_object('ok', true, 'anulados', v_n, 'numero', v_sol.numero);
end;
$function$;
