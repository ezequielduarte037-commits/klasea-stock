CREATE OR REPLACE FUNCTION public.rrhh_empleado_controlar_alta()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_actor uuid := auth.uid();
  v_panol boolean;
  v_gestor boolean;
begin
  -- Migraciones y tareas de mantenimiento sin sesión de usuario.
  if v_actor is null then return new; end if;
  select lower(coalesce(p.role::text,'')) = 'panol' into v_panol from public.profiles p where p.id = v_actor;
  v_gestor := public.rrhh_puede_gestionar_altas(v_actor);
  if tg_op = 'INSERT' then
    if coalesce(v_panol,false) then
      new.provisorio := true;
      new.alta_origen := 'panol';
    elsif not v_gestor and not new.provisorio then
      raise exception 'El alta definitiva la confirma RRHH o Técnica' using errcode = '42501';
    end if;
    new.alta_creado_por := v_actor;
    new.alta_confirmado_at := case when not new.provisorio then now() end;
    new.alta_confirmado_por := case when not new.provisorio then v_actor end;
  else
    if old.provisorio is distinct from new.provisorio and not v_gestor then
      raise exception 'El alta definitiva la confirma RRHH o Técnica' using errcode = '42501';
    end if;
    new.alta_origen := old.alta_origen;
    new.alta_creado_por := old.alta_creado_por;
    new.alta_confirmado_at := old.alta_confirmado_at;
    new.alta_confirmado_por := old.alta_confirmado_por;
    if old.provisorio and not new.provisorio then
      if nullif(trim(new.nombre),'') is null or coalesce(new.dni,'') !~ '^[0-9]{5,10}$' then
        raise exception 'Completá el nombre y un DNI válido antes de confirmar el alta';
      end if;
      new.alta_confirmado_at := now();
      new.alta_confirmado_por := v_actor;
    end if;
  end if;
  if new.provisorio then new.ficha := false; end if;
  return new;
end;
$function$;
