CREATE OR REPLACE FUNCTION public.panol_productos_revision_guardar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.revisado is true and old.revisado is not true and new.es_consumible is not true
     and not public.panol_puede_confirmar_ficha() and exists (
       select 1 from public.profiles p where p.role::text='panol' and (p.id=old.created_by or p.id=auth.uid())
     ) then
    raise exception 'La ficha debe confirmarla Técnica o un administrador.' using errcode='42501';
  end if;
  return new;
end;
$function$;
