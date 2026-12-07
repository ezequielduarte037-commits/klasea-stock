-- La matriz de una línea copia su cantidad a los renglones "matriz" de todas
-- las obras de esa línea (trigger trg_panol_material_modelo_sync_obras).
--
-- Hasta hoy también cambiaba los renglones que ya estaban en el estante o que
-- ya se habían retirado. En pañol el stock se calcula con la cantidad de esos
-- renglones, así que subir la matriz creaba mercadería que no existía y bajarla
-- la hacía desaparecer. Caso del 07/12/2026: la matriz K52 pasó de 2 a 3 TV 43"
-- y aparecieron 5 TV de más en 52-24, 52-25 y 52-26. El mismo cambio le sacó
-- un TV 32" al 52-25. Desde agosto pasó lo mismo con cables, cintas, borneras,
-- bisagras y otros ~50 renglones.
--
-- Ahora sólo se tocan los renglones que todavía son un pedido: nada recibido,
-- en pañol, retirado ni con retiros parciales. Lo que ya llegó queda con la
-- cantidad que llegó. Si la matriz sube después de eso, la diferencia se pide
-- como adicional desde la lista de obra.

create or replace function public.sincronizar_cantidad_matriz_en_obras(p_material_id uuid, p_modelo text, p_cantidad numeric)
 returns integer
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_modelo text := regexp_replace(regexp_replace(upper(trim(coalesce(p_modelo, ''))), '[^A-Z0-9]+', '', 'g'), '^K', '');
  v_actualizadas integer := 0;
begin
  if p_material_id is null or v_modelo = '' or p_cantidad is null or p_cantidad <= 0 then
    return 0;
  end if;

  perform set_config('app.audit_origin', 'matriz_linea', true);
  perform set_config('app.audit_note', format('Cantidad sincronizada desde la matriz %s.', v_modelo), true);

  update public.panol_obra_materiales_snapshot snapshot
     set cantidad = p_cantidad,
         updated_at = now()
   where coalesce(snapshot.requisito_material_id, snapshot.material_id) = p_material_id
     and lower(coalesce(snapshot.source, 'matriz')) = 'matriz'
     and lower(coalesce(snapshot.tipo, 'base')) not in ('addon', 'adicional', 'opcional')
     and public.panol_modelo_de_obra(snapshot.obra_id) = v_modelo
     -- Lo que ya está en el estante o se retiró es stock, no un pedido.
     and lower(coalesce(snapshot.estado, 'pendiente')) not in ('en_panol', 'recibido', 'parcial', 'egresado')
     and lower(coalesce(snapshot.recepcion_estado, '')) not in ('recibido', 'parcial', 'egresado')
     and coalesce(snapshot.cantidad_egresada, 0) = 0
     and snapshot.cantidad is distinct from p_cantidad;

  get diagnostics v_actualizadas = row_count;
  return v_actualizadas;
end;
$function$;
