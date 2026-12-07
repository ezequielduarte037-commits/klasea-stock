CREATE OR REPLACE FUNCTION public.notificaciones_marcar_leidas(p_lecturas jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Usuario no autenticado'; end if;
  if not exists(select 1 from public.profiles p where p.id=v_uid and coalesce((to_jsonb(p)->>'activo')::boolean,true) and not p.is_demo and p.role::text <> 'cliente') then
    raise exception 'Esta cuenta no puede guardar lecturas operativas';
  end if;
  if jsonb_typeof(p_lecturas) is distinct from 'array' or jsonb_array_length(p_lecturas) > 500 then
    raise exception 'Las lecturas deben ser una lista de hasta 500 avisos';
  end if;
  if exists (select 1 from jsonb_array_elements(p_lecturas) x
    where length(coalesce(x->>'clave','')) not between 1 and 200
      or x->>'leida_hasta' is null) then
    raise exception 'Lectura inválida';
  end if;
  insert into public.notificaciones_lecturas(user_id, clave, leida_hasta)
  select v_uid, x->>'clave', least(max((x->>'leida_hasta')::timestamptz), now())
    from jsonb_array_elements(p_lecturas) x group by x->>'clave'
  on conflict (user_id, clave) do update
    set leida_hasta = greatest(notificaciones_lecturas.leida_hasta, excluded.leida_hasta), updated_at = now();
end;
$function$;
