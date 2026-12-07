CREATE OR REPLACE FUNCTION public.torneria_aplicar_metadata_item_plantilla()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_resultado boolean;
  v_fuentes text[];
  v_planos jsonb;
begin
  if new.plantilla_item_id is null then
    return new;
  end if;

  select es_resultado, resultado_de, planos
    into v_resultado, v_fuentes, v_planos
    from public.torneria_plantilla_items
   where id = new.plantilla_item_id;

  new.es_resultado := coalesce(v_resultado, false);
  new.resultado_de := coalesce(v_fuentes, '{}');
  new.planos := coalesce(v_planos, '[]'::jsonb);
  if new.es_resultado then
    new.compra_estado := 'no_aplica';
    new.solicitado_por_torneria := false;
  end if;
  return new;
end;
$function$;
