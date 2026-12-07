CREATE OR REPLACE FUNCTION public.tecnica_anular_codigo(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then raise exception 'Usuario no autenticado'; end if;
  update public.tecnica_codigos
     set anulado_at = now()
   where id = p_id and tecnico_id = auth.uid() and usado_at is null and anulado_at is null;
  if not found then
    raise exception 'Ese código ya se usó, venció o no es tuyo.';
  end if;
  return jsonb_build_object('ok', true);
end;
$function$;
