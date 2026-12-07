CREATE OR REPLACE FUNCTION public.revision_deshacer(p_item uuid)
 RETURNS revision_items
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_item public.revision_items;
begin
  select * into v_item from public.revision_items where id = p_item for update;
  if not found then raise exception 'La revisión ya no existe.'; end if;
  if not public.revision_es_dueno(v_item.modelo) then
    raise exception 'Sólo los dueños de la línea K% pueden cambiar esta revisión.', v_item.modelo;
  end if;
  perform public.revision_aplicar_deshacer(v_item);
  update public.revision_items set respuesta = null, valor = null, nota = null, respondido_por = null,
    respondido_at = null, deshacer = null
  where id = p_item returning * into v_item;
  perform public.revision_actualizar_avance(v_item.revision_id);
  return v_item;
end;
$function$;
