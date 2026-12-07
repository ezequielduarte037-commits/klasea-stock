CREATE OR REPLACE FUNCTION public.panol_snapshot_set_requisito_default()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if new.requisito_material_id is null and new.material_id is not null then
    -- Si el material es el producto asignado a un requisito, la fila pertenece
    -- a ESE requisito. Apuntarlo a sí mismo crea una identidad distinta de la
    -- de la matriz y el renglón queda paralelo en vez de acreditarse.
    select rp.requisito_material_id
      into new.requisito_material_id
      from public.panol_requisito_productos rp
     where rp.producto_material_id = new.material_id
       and rp.activo is not false
     order by rp.updated_at desc nulls last
     limit 1;

    -- Sin vínculo no hay requisito aparte: es stock directo y el material es su
    -- propia necesidad. Ese caso sí era correcto y se conserva.
    if new.requisito_material_id is null then
      new.requisito_material_id := new.material_id;
    end if;
  end if;
  return new;
end;
$function$;
