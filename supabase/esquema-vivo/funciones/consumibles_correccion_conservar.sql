CREATE OR REPLACE FUNCTION public.consumibles_correccion_conservar()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare v_original public.consumibles_movimientos;
begin
  if new.correccion_de is null then return new; end if;
  if current_user in ('authenticated','anon') then
    raise exception 'Usá la corrección de movimientos para editar un retiro';
  end if;
  select * into strict v_original from public.consumibles_movimientos where id = new.correccion_de;
  new.empleado_id := v_original.empleado_id;
  new.empleado_nombre := v_original.empleado_nombre;
  new.empleado_dni := v_original.empleado_dni;
  new.empleado_empresa := v_original.empleado_empresa;
  new.empleado_externo := v_original.empleado_externo;
  new.metodo_firma := v_original.metodo_firma;
  new.created_at := v_original.created_at;
  if new.material_id = v_original.material_id then
    new.costo_unitario_ars := v_original.costo_unitario_ars;
  end if;
  return new;
end;
$function$;
