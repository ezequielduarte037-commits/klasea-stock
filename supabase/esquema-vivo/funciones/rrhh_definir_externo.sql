CREATE OR REPLACE FUNCTION public.rrhh_definir_externo(p_id uuid, p_externo boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_emp public.rrhh_empleados;
begin
  if not public.rrhh_puede_gestionar_altas(auth.uid()) then
    raise exception 'RRHH o Técnica definen quién es externo' using errcode='42501';
  end if;
  if p_externo is null then raise exception 'Elegí si la persona es externa'; end if;
  update public.rrhh_empleados set externo=p_externo where id=p_id returning * into v_emp;
  if not found then raise exception 'No se encontró la persona'; end if;
  return to_jsonb(v_emp);
end;
$function$;
