CREATE OR REPLACE FUNCTION public.rrhh_empleado_controlar_externo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is not null and old.externo is distinct from new.externo
     and not public.rrhh_puede_gestionar_altas(auth.uid()) then
    raise exception 'RRHH o Técnica definen quién es externo' using errcode='42501';
  end if;
  return new;
end;
$function$;
