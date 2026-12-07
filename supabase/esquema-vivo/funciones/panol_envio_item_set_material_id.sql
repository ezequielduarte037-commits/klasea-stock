CREATE OR REPLACE FUNCTION public.panol_envio_item_set_material_id()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.obra_snapshot_item_id is not null then
    select
      coalesce(new.material_id, s.material_id),
      coalesce(new.requisito_material_id, s.requisito_material_id, s.material_id),
      case
        when coalesce(new.especificaciones, '{}'::jsonb) = '{}'::jsonb then coalesce(s.especificaciones, '{}'::jsonb)
        else new.especificaciones
      end
      into new.material_id, new.requisito_material_id, new.especificaciones
      from public.panol_obra_materiales_snapshot s
     where s.id = new.obra_snapshot_item_id
     limit 1;
  end if;
  return new;
end;
$function$;
