CREATE OR REPLACE FUNCTION public.equipos_registrar_movimiento()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_tipo text;
begin
  if tg_op = 'INSERT' then
    v_tipo := case when new.estado = 'comprado' then 'compra' else 'alta' end;
  elsif old.estado is not distinct from new.estado
        and old.obra_codigo is not distinct from new.obra_codigo then
    return new;
  elsif new.estado = 'baja' then
    v_tipo := 'baja';
  elsif new.estado = 'entregado' then
    v_tipo := 'entrega';
  elsif old.estado = 'comprado' and new.estado <> 'comprado' then
    v_tipo := 'retiro';
  elsif old.obra_codigo is not null and new.obra_codigo is not null then
    v_tipo := case when old.obra_codigo <> new.obra_codigo then 'cambio_barco'
                   when new.estado = 'instalado' then 'instalacion'
                   when old.estado = 'pedido' then 'ingreso'
                   else 'otro' end;
  elsif old.obra_codigo is not null then
    v_tipo := 'devuelto';
  elsif new.estado = 'instalado' then
    v_tipo := 'instalacion';
  elsif old.estado = 'pedido' then
    v_tipo := 'ingreso';
  elsif new.estado = 'asignado' then
    v_tipo := 'reserva';
  else
    v_tipo := 'otro';
  end if;

  insert into public.equipo_movimientos
    (equipo_id, tipo, estado_anterior, estado_nuevo, obra_anterior, obra_nueva, nota, hecho_por)
  values (
    new.id, v_tipo,
    case when tg_op = 'UPDATE' then old.estado end, new.estado,
    case when tg_op = 'UPDATE' then old.obra_codigo end, new.obra_codigo,
    nullif(current_setting('equipos.nota', true), ''),
    auth.uid()
  );
  return new;
end;
$function$;
