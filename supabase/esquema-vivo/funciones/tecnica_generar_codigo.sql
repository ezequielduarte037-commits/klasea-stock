CREATE OR REPLACE FUNCTION public.tecnica_generar_codigo()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_yo uuid := auth.uid();
  v_hash text;
  v_codigo text;
  v_bytes bytea;
  v_row public.tecnica_codigos;
  v_intento int := 0;
begin
  if v_yo is null then raise exception 'Usuario no autenticado'; end if;
  if not public.es_tecnica_o_admin(v_yo) then
    raise exception 'Sólo quien autoriza retiros puede generar códigos.';
  end if;
  if (select count(*) from public.tecnica_codigos
       where tecnico_id = v_yo and usado_at is null and anulado_at is null and vence_at > now()) >= 30 then
    raise exception 'Tenés 30 códigos sin usar. Anulá alguno antes de generar otro.';
  end if;

  select pin_hash into v_hash from public.tecnica_pines where profile_id = v_yo;
  loop
    v_intento := v_intento + 1;
    if v_intento > 50 then raise exception 'No se pudo generar el código. Probá de nuevo.'; end if;
    v_bytes := extensions.gen_random_bytes(3);
    v_codigo := lpad((((get_byte(v_bytes, 0) << 16) | (get_byte(v_bytes, 1) << 8) | get_byte(v_bytes, 2)) % 1000000)::text, 6, '0');
    continue when v_codigo ~ '^(.)\1{5}$' or v_codigo in ('123456', '654321', '012345', '543210', '123123', '112233');
    continue when v_hash is not null and extensions.crypt(v_codigo, v_hash) = v_hash;
    continue when exists (select 1 from public.tecnica_codigos
                           where tecnico_id = v_yo and codigo = v_codigo and usado_at is null
                             and anulado_at is null and vence_at > now());
    exit;
  end loop;

  insert into public.tecnica_codigos (tecnico_id, codigo, vence_at)
  values (v_yo, v_codigo, now() + interval '24 hours')
  returning * into v_row;
  return jsonb_build_object('id', v_row.id, 'codigo', v_row.codigo, 'vence_at', v_row.vence_at);
end;
$function$;
