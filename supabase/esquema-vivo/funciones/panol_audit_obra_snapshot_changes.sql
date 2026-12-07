CREATE OR REPLACE FUNCTION public.panol_audit_obra_snapshot_changes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_origin text := coalesce(nullif(current_setting('app.audit_origin', true), ''), 'trigger');
  v_note text := nullif(current_setting('app.audit_note', true), '');
  v_context jsonb := jsonb_build_object('txid', txid_current());
  v_change record;
begin
  if tg_op <> 'UPDATE' then return new; end if;

  for v_change in
    select * from (values
      ('estado'::text, to_jsonb(old.estado), to_jsonb(new.estado)),
      ('recepcion_estado'::text, to_jsonb(old.recepcion_estado), to_jsonb(new.recepcion_estado)),
      ('recepcion_nota'::text, to_jsonb(old.recepcion_nota), to_jsonb(new.recepcion_nota)),
      ('cantidad'::text, to_jsonb(old.cantidad), to_jsonb(new.cantidad)),
      ('egreso_nota'::text, to_jsonb(old.egreso_nota), to_jsonb(new.egreso_nota)),
      ('variante'::text, to_jsonb(old.variante), to_jsonb(new.variante)),
      ('requisito_material_id'::text, to_jsonb(old.requisito_material_id), to_jsonb(new.requisito_material_id)),
      ('material_id'::text, to_jsonb(old.material_id), to_jsonb(new.material_id)),
      ('especificaciones'::text, old.especificaciones, new.especificaciones)
    ) as c(campo, valor_anterior, valor_nuevo)
  loop
    if v_change.valor_anterior is distinct from v_change.valor_nuevo then
      insert into public.panol_obra_materiales_snapshot_audit (
        snapshot_id, obra_id, material_id, descripcion, campo,
        valor_anterior, valor_nuevo, nota, actor_id, origen, contexto
      ) values (
        new.id, new.obra_id, new.material_id, new.descripcion, v_change.campo,
        v_change.valor_anterior, v_change.valor_nuevo,
        coalesce(v_note, case
          when v_change.campo = 'especificaciones' then 'Especificaciones tecnicas actualizadas'
          when v_change.campo = 'material_id' then 'Producto concreto actualizado'
          else null
        end),
        v_actor, v_origin, v_context
      );
    end if;
  end loop;
  return new;
end;
$function$;
