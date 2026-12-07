CREATE OR REPLACE FUNCTION public.torneria_heredar_insumo_de_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_insumo boolean;
begin
  if new.plantilla_item_id is null or new.es_insumo then
    return new;
  end if;

  select es_insumo into v_insumo
    from public.torneria_plantilla_items
   where id = new.plantilla_item_id;

  new.es_insumo := coalesce(v_insumo, false);
  return new;
end;
$function$;
