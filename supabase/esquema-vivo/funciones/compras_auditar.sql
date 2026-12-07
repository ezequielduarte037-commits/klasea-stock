CREATE OR REPLACE FUNCTION public.compras_auditar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_new jsonb;
  v_old jsonb;
  v_actor uuid := auth.uid();
  v_nombre text;
  v_desc text;
  v_mat text;
  v_etapa_obra uuid;
  v_etapa_tpl uuid;
begin
  v_new := case when TG_OP = 'DELETE' then to_jsonb(OLD) else to_jsonb(NEW) end;
  v_old := case when TG_OP = 'INSERT' then null else to_jsonb(OLD) end;

  select username into v_nombre from profiles where id = v_actor;

  if TG_TABLE_NAME = 'obra_compra_etapas' then
    v_etapa_obra := (v_new ->> 'id')::uuid;
    v_desc := case TG_OP
      when 'INSERT' then 'Creó la etapa "' || coalesce(v_new ->> 'nombre', '') || '"'
      when 'DELETE' then 'Borró la etapa "' || coalesce(v_new ->> 'nombre', '') || '"'
      when 'UPDATE' then
        case when (v_old ->> 'nombre') is distinct from (v_new ->> 'nombre')
          then 'Renombró la etapa: "' || coalesce(v_old ->> 'nombre', '') || '" → "' || coalesce(v_new ->> 'nombre', '') || '"'
        when (v_old ->> 'estado') is distinct from (v_new ->> 'estado')
          then 'Cambió el estado a "' || coalesce(v_new ->> 'estado', '') || '"'
        else 'Editó la etapa "' || coalesce(v_new ->> 'nombre', '') || '"' end
      end;

  elsif TG_TABLE_NAME = 'obra_compra_etapa_materiales' then
    v_etapa_obra := (v_new ->> 'obra_compra_etapa_id')::uuid;
    select descripcion into v_mat from panol_materiales where id = (v_new ->> 'material_id')::uuid;
    v_mat := coalesce(v_mat, 'un material');
    v_desc := case TG_OP
      when 'INSERT' then 'Agregó ' || v_mat || ' (' || coalesce(v_new ->> 'cantidad', '') || ' ' || coalesce(v_new ->> 'unidad', '') || ')'
      when 'DELETE' then 'Quitó ' || v_mat
      when 'UPDATE' then
        case when (v_old ->> 'cantidad') is distinct from (v_new ->> 'cantidad')
          then 'Cambió la cantidad de ' || v_mat || ': ' || coalesce(v_old ->> 'cantidad', '') || ' → ' || coalesce(v_new ->> 'cantidad', '')
        else 'Editó ' || v_mat end
      end;

  elsif TG_TABLE_NAME = 'linea_compra_etapas' then
    v_etapa_tpl := (v_new ->> 'id')::uuid;
    v_desc := case TG_OP
      when 'INSERT' then 'Creó la etapa de plantilla "' || coalesce(v_new ->> 'nombre', '') || '"'
      when 'DELETE' then 'Borró la etapa de plantilla "' || coalesce(v_new ->> 'nombre', '') || '"'
      else 'Editó la etapa de plantilla "' || coalesce(v_new ->> 'nombre', '') || '"' end;

  elsif TG_TABLE_NAME = 'linea_compra_etapa_materiales' then
    v_etapa_tpl := (v_new ->> 'compra_etapa_id')::uuid;
    select descripcion into v_mat from panol_materiales where id = (v_new ->> 'material_id')::uuid;
    v_mat := coalesce(v_mat, 'un material');
    v_desc := case TG_OP
      when 'INSERT' then 'Agregó ' || v_mat || ' a la plantilla'
      when 'DELETE' then 'Quitó ' || v_mat || ' de la plantilla'
      else 'Editó ' || v_mat || ' en la plantilla' end;
  end if;

  insert into compras_auditoria (
    tabla, registro_id, obra_compra_etapa_id, compra_etapa_id, accion,
    descripcion, datos_antes, datos_despues, actor_id, actor_nombre
  ) values (
    TG_TABLE_NAME,
    (v_new ->> 'id')::uuid,
    v_etapa_obra,
    v_etapa_tpl,
    lower(TG_OP),
    v_desc,
    v_old,
    case when TG_OP = 'DELETE' then null else v_new end,
    v_actor,
    coalesce(v_nombre, 'sistema')
  );

  return case when TG_OP = 'DELETE' then OLD else NEW end;
end;
$function$;
