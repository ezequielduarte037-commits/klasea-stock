CREATE OR REPLACE FUNCTION public.consumibles_config_registrar_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.consumibles_config_audit(material_id, antes, despues, actor_id, motivo)
  values (new.material_id, case when tg_op = 'UPDATE' then to_jsonb(old) else null end,
    to_jsonb(new), auth.uid(), coalesce(nullif(current_setting('klasea.consumibles_motivo',true),''),'Edición de ficha'));
  return new;
end;
$function$;
