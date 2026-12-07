CREATE OR REPLACE FUNCTION public.muebles_ot_descartar_override(p_lote_id uuid, p_tipo text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_ot public.muebles_ordenes_trabajo%rowtype;
begin
  select * into v_ot
  from public.muebles_ordenes_trabajo
  where lote_id = p_lote_id and tipo = p_tipo;

  if v_ot.id is null then return; end if;

  insert into public.prod_muebles_lotes_historial (
    lote_id, accion, detalle, usuario_id
  ) values (
    p_lote_id,
    'OT particular descartada; vuelve a plantilla de línea',
    jsonb_build_object('tipo', p_tipo, 'numero_ot', v_ot.numero_ot, 'titulo', v_ot.titulo),
    auth.uid()
  );

  delete from public.muebles_ordenes_trabajo where id = v_ot.id;
end;
$function$;
