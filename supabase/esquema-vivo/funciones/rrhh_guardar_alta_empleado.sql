CREATE OR REPLACE FUNCTION public.rrhh_guardar_alta_empleado(p_id uuid, p_datos jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_emp public.rrhh_empleados;
  v_nombre text := trim(coalesce(p_datos->>'nombre',''));
  v_dni text := trim(coalesce(p_datos->>'dni',''));
  v_grupo text := coalesce(p_datos->>'grupo','casa');
  v_nfc text;
begin
  if not public.rrhh_puede_gestionar_altas(auth.uid()) then
    raise exception 'El alta definitiva la confirma RRHH o Técnica' using errcode = '42501';
  end if;
  if v_nombre = '' or v_dni !~ '^[0-9]{5,10}$' then
    raise exception 'Completá el nombre y un DNI válido antes de confirmar el alta';
  end if;
  if v_grupo not in ('casa','contratista','sin_asignar') then raise exception 'Revisá el grupo'; end if;
  if nullif(p_datos->>'sede','') is not null and p_datos->>'sede' not in ('Pampa','Chubut') then raise exception 'Revisá la sede'; end if;
  if p_id is not null then
    select * into v_emp from public.rrhh_empleados where id = p_id for update;
    if not found then raise exception 'No se encontró la persona provisoria'; end if;
    if not v_emp.provisorio then raise exception 'Este legajo ya está confirmado. Actualizá la lista'; end if;
  end if;
  v_nfc := case when p_datos ? 'nfc_uid'
    then nullif(upper(regexp_replace(coalesce(p_datos->>'nfc_uid',''),'[^0-9a-zA-Z]','','g')),'') else v_emp.nfc_uid end;
  if p_id is null then
    insert into public.rrhh_empleados(nombre,dni,grupo,sede,contratista_id,ficha,activo,notas,nfc_uid,foto_url,nfc_asignado_at,nfc_asignado_por,externo)
    values(v_nombre,v_dni,v_grupo,nullif(p_datos->>'sede',''),
      case when v_grupo='contratista' then nullif(p_datos->>'contratista_id','')::uuid end,
      coalesce((p_datos->>'ficha')::boolean,true),coalesce((p_datos->>'activo')::boolean,true),
      nullif(trim(p_datos->>'notas'),''),v_nfc,nullif(trim(p_datos->>'foto_url'),''),
      case when v_nfc is not null then now() end,case when v_nfc is not null then auth.uid() end,coalesce((p_datos->>'externo')::boolean,false))
    returning * into v_emp;
  else
    update public.rrhh_empleados set nombre=v_nombre,dni=v_dni,grupo=v_grupo,sede=nullif(p_datos->>'sede',''),
      contratista_id=case when v_grupo='contratista' then nullif(p_datos->>'contratista_id','')::uuid end,
      ficha=coalesce((p_datos->>'ficha')::boolean,ficha),activo=coalesce((p_datos->>'activo')::boolean,activo),
      notas=case when p_datos ? 'notas' then nullif(trim(p_datos->>'notas'),'') else notas end,
      foto_url=case when p_datos ? 'foto_url' then nullif(trim(p_datos->>'foto_url'),'') else foto_url end,
      nfc_asignado_at=case when v_nfc is distinct from nfc_uid then case when v_nfc is not null then now() end else nfc_asignado_at end,
      nfc_asignado_por=case when v_nfc is distinct from nfc_uid then case when v_nfc is not null then auth.uid() end else nfc_asignado_por end,
      nfc_uid=v_nfc,provisorio=false,externo=coalesce((p_datos->>'externo')::boolean,externo)
    where id=p_id returning * into v_emp;
  end if;
  return to_jsonb(v_emp);
end;
$function$;
