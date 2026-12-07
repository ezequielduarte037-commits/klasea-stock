CREATE OR REPLACE FUNCTION public.portal_proveedor_link(p_proveedor text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_token text; v_nombre text := btrim(coalesce(p_proveedor,''));
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if v_nombre = '' then raise exception 'Falta el proveedor'; end if;
  select token into v_token from portal_proveedor_tokens
   where lower(proveedor) = lower(v_nombre) and activo limit 1;
  if v_token is null then
    insert into portal_proveedor_tokens (proveedor) values (v_nombre) returning token into v_token;
  end if;
  return v_token;
end $function$;
