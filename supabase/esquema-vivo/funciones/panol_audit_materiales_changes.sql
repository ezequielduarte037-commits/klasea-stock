CREATE OR REPLACE FUNCTION public.panol_audit_materiales_changes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_origin text := coalesce(nullif(current_setting('app.audit_origin', true), ''), 'trigger');
  v_context jsonb := jsonb_build_object('txid', txid_current());
  v_change record;
begin
  if tg_op <> 'UPDATE' then
    return new;
  end if;

  for v_change in
    select *
    from (values
      ('descripcion'::text, to_jsonb(old.descripcion), to_jsonb(new.descripcion)),
      ('proveedor'::text, to_jsonb(old.proveedor), to_jsonb(new.proveedor)),
      ('proveedor_id'::text, to_jsonb(old.proveedor_id), to_jsonb(new.proveedor_id)),
      ('categoria_id'::text, to_jsonb(old.categoria_id), to_jsonb(new.categoria_id)),
      ('codigo'::text, to_jsonb(old.codigo), to_jsonb(new.codigo)),
      ('codigo_barra'::text, to_jsonb(old.codigo_barra), to_jsonb(new.codigo_barra)),
      ('unidad_medida'::text, to_jsonb(old.unidad_medida), to_jsonb(new.unidad_medida)),
      ('precio_unitario'::text, to_jsonb(old.precio_unitario), to_jsonb(new.precio_unitario)),
      ('moneda'::text, to_jsonb(old.moneda), to_jsonb(new.moneda)),
      ('variantes'::text, to_jsonb(old.variantes), to_jsonb(new.variantes)),
      ('notas'::text, to_jsonb(old.notas), to_jsonb(new.notas)),
      ('imagen_url'::text, to_jsonb(old.imagen_url), to_jsonb(new.imagen_url)),
      ('revisado'::text, to_jsonb(old.revisado), to_jsonb(new.revisado)),
      ('activo'::text, to_jsonb(old.activo), to_jsonb(new.activo))
    ) as c(campo, valor_anterior, valor_nuevo)
  loop
    if v_change.valor_anterior is distinct from v_change.valor_nuevo then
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
        v_change.campo,
        v_change.valor_anterior,
        v_change.valor_nuevo,
        v_actor,
        v_origin,
        v_context
      );
    end if;
  end loop;

  return new;
end;
$function$;
