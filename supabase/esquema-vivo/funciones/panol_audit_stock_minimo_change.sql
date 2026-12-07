CREATE OR REPLACE FUNCTION public.panol_audit_stock_minimo_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if old.stock_minimo is distinct from new.stock_minimo then
    insert into public.panol_materiales_audit (
      material_id,
      material_descripcion,
      campo,
      valor_anterior,
      valor_nuevo,
      actor_id,
      origen,
      contexto
    )
    values (
      new.id,
      new.descripcion,
      'stock_minimo',
      to_jsonb(old.stock_minimo),
      to_jsonb(new.stock_minimo),
      auth.uid(),
      'stock_maestro',
      jsonb_build_object('txid', txid_current())
    );
  end if;
  return new;
end;
$function$;
