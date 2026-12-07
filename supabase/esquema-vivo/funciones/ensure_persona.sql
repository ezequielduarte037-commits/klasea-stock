CREATE OR REPLACE FUNCTION public.ensure_persona(p_nombre text)
 RETURNS uuid
 LANGUAGE plpgsql
AS $function$
declare
  v_norm text;
  v_id uuid;
begin
  v_norm := public.normalize_persona(p_nombre);

  if v_norm = '' then
    return null;
  end if;

  insert into public.personas (nombre, nombre_norm)
  values (trim(p_nombre), v_norm)
  on conflict (nombre_norm) do update
    set nombre = excluded.nombre
  returning id into v_id;

  return v_id;
end;
$function$;
