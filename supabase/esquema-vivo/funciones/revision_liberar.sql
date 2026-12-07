CREATE OR REPLACE FUNCTION public.revision_liberar(p_modelo text, p_nota text DEFAULT NULL::text)
 RETURNS revision_liberaciones
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_lib public.revision_liberaciones; v_faltan integer; v_corregir integer; v_quien text;
begin
  if not public.revision_es_dueno(p_modelo) then raise exception 'Sólo los dueños de la línea K% pueden liberarla.', p_modelo; end if;
  select count(*) filter (where respuesta is null), count(*) filter (where respuesta in ('corregir','otro'))
    into v_faltan, v_corregir from public.revision_items where modelo = p_modelo;
  if v_faltan > 0 then raise exception 'Faltan % respuestas para liberar la K%.', v_faltan, p_modelo; end if;
  if v_corregir > 0 then raise exception 'Hay % cosas marcadas para corregir: resolvelas y marcalas como bien.', v_corregir; end if;
  update public.revision_liberaciones set vigente = false where modelo = p_modelo and vigente;
  insert into public.revision_liberaciones(modelo, liberada_por, nota)
  values (p_modelo, auth.uid(), nullif(btrim(coalesce(p_nota, '')), '')) returning * into v_lib;
  select username into v_quien from public.profiles where id = auth.uid();
  perform public.notificaciones_push_encolar(
    coalesce((select array_agg(p.id) from public.profiles p where p.role::text = 'compras' or p.is_admin or p.role::text = 'admin'), '{}'::uuid[]),
    auth.uid(), 'compras', 'revision-liberada:' || v_lib.id,
    jsonb_build_object('title', 'Matriz K' || p_modelo || ' lista para comprar',
      'body', coalesce(v_quien, 'Técnica') || ' revisó la matriz y la liberó: ya se puede usar para comprar.',
      'url', '/revisiones', 'tag', 'revision-liberada:' || p_modelo));
  return v_lib;
end;
$function$;
