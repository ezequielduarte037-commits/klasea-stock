CREATE OR REPLACE FUNCTION public.tecnica_guardar_pin(p_pin text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_pin text := btrim(coalesce(p_pin, ''));
begin
  if auth.uid() is null then raise exception 'Usuario no autenticado'; end if;
  if not public.es_tecnica_o_admin(auth.uid()) then
    raise exception 'Sólo Técnica puede tener PIN de autorización.';
  end if;
  if v_pin !~ '^[0-9]{6}$' then
    raise exception 'El PIN tiene que tener 6 números.';
  end if;
  if v_pin ~ '^(.)\1{5}$' or v_pin in ('123456', '654321', '012345', '543210', '123123', '112233') then
    raise exception 'Ese PIN es muy fácil de adivinar. Elegí otro.';
  end if;
  insert into public.tecnica_pines (profile_id, pin_hash, actualizado_at)
  values (auth.uid(), extensions.crypt(v_pin, extensions.gen_salt('bf')), now())
  on conflict (profile_id) do update
     set pin_hash = excluded.pin_hash, actualizado_at = now();
  return jsonb_build_object('ok', true);
end;
$function$;
