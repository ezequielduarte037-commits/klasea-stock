CREATE OR REPLACE FUNCTION public.obra_memorias_registrar_cambios()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
  v_new jsonb := to_jsonb(new);
  v_old_x jsonb := coalesce(v_old -> 'extras', '{}'::jsonb);
  v_new_x jsonb := coalesce(v_new -> 'extras', '{}'::jsonb);
  k text;
begin
  for k in select jsonb_object_keys(v_new) loop
    continue when k in ('id', 'obra_id', 'obra_codigo', 'created_at', 'updated_at', 'updated_by', 'extras');
    if nullif(v_old ->> k, '') is distinct from nullif(v_new ->> k, '') then
      insert into public.obra_memoria_cambios(memoria_id, obra_codigo, obra_id, campo, antes, despues, user_id)
      values (new.id, new.obra_codigo, new.obra_id, k, nullif(v_old ->> k, ''), nullif(v_new ->> k, ''), auth.uid());
    end if;
  end loop;

  for k in select jsonb_object_keys(v_old_x || v_new_x) loop
    if nullif(v_old_x ->> k, '') is distinct from nullif(v_new_x ->> k, '') then
      insert into public.obra_memoria_cambios(memoria_id, obra_codigo, obra_id, campo, antes, despues, user_id)
      values (new.id, new.obra_codigo, new.obra_id, k, nullif(v_old_x ->> k, ''), nullif(v_new_x ->> k, ''), auth.uid());
    end if;
  end loop;

  return null;
end;
$function$;
