CREATE OR REPLACE FUNCTION public.panol_marcar_movimiento_anulado(p_snapshot_id uuid, p_nota text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_row public.panol_obra_materiales_snapshot%rowtype;
  v_nota text := coalesce(nullif(btrim(p_nota), ''), '[anulado]');
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;

  select *
    into v_row
    from public.panol_obra_materiales_snapshot
   where id = p_snapshot_id;

  if not found then
    raise exception 'Movimiento no encontrado';
  end if;

  if not (
    public.is_panol_manager(v_uid)
    or (coalesce(v_row.stock_sede, '') <> '' and public.can_receive_envio(v_row.stock_sede, v_uid))
  ) then
    raise exception 'Sin permiso para anular movimiento';
  end if;

  update public.panol_obra_materiales_snapshot
     set notas = concat_ws(E'\n', nullif(notas, ''), v_nota),
         egreso_nota = case
           when estado = 'egresado' then concat_ws(E'\n', nullif(egreso_nota, ''), v_nota)
           else egreso_nota
         end,
         stock_nota = concat_ws(E'\n', nullif(stock_nota, ''), v_nota),
         updated_at = now()
   where id = p_snapshot_id;

  return true;
end;
$function$;
