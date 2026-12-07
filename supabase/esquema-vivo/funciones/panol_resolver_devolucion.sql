CREATE OR REPLACE FUNCTION public.panol_resolver_devolucion(p_devolucion_id uuid, p_estado text, p_proveedor_id uuid DEFAULT NULL::uuid, p_destino text DEFAULT NULL::text, p_notas text DEFAULT NULL::text, p_destino_tipo text DEFAULT NULL::text, p_responsable text DEFAULT NULL::text, p_costo_reparacion numeric DEFAULT NULL::numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_dev public.panol_devoluciones%rowtype;
  v_cierra boolean;
  v_recupera boolean;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;

  select * into v_dev from public.panol_devoluciones where id = p_devolucion_id;
  if not found then
    raise exception 'Devolucion inexistente';
  end if;
  if p_estado not in (
    'devuelto', 'en_reparacion', 'esperando_reposicion',
    'reparado', 'repuesto', 'nota_credito', 'rechazado', 'descartado'
  ) then
    raise exception 'Estado invalido: %', p_estado;
  end if;
  if p_destino_tipo is not null and p_destino_tipo not in ('proveedor', 'taller', 'interno') then
    raise exception 'Destino invalido: %', p_destino_tipo;
  end if;
  if p_responsable is not null and p_responsable not in ('proveedor', 'nosotros', 'sin_definir') then
    raise exception 'Responsable invalido: %', p_responsable;
  end if;

  v_cierra := p_estado in ('reparado', 'repuesto', 'nota_credito', 'rechazado', 'descartado');
  v_recupera := p_estado in ('reparado', 'repuesto');

  update public.panol_devoluciones
     set estado = p_estado,
         proveedor_id = coalesce(p_proveedor_id, proveedor_id),
         destino = coalesce(p_destino, destino),
         destino_tipo = coalesce(p_destino_tipo, destino_tipo),
         responsable = coalesce(p_responsable, responsable),
         costo_reparacion = coalesce(p_costo_reparacion, costo_reparacion),
         notas = coalesce(p_notas, notas),
         decidido_at = case
           when decidido_at is null and p_estado <> 'devuelto' then now()
           else decidido_at end,
         decidido_por = case
           when decidido_por is null and p_estado <> 'devuelto' then v_uid
           else decidido_por end,
         salida_at = case
           when salida_at is null and p_estado in ('en_reparacion', 'esperando_reposicion') then now()
           else salida_at end,
         cerrado_at = case when v_cierra then now() else null end,
         updated_at = now()
   where id = p_devolucion_id;

  if v_recupera and v_dev.snapshot_id is not null then
    update public.panol_obra_materiales_snapshot
       set cantidad_en_reclamo = greatest(0, coalesce(cantidad_en_reclamo, 0) - v_dev.cantidad),
           updated_at = now()
     where id = v_dev.snapshot_id;
  end if;

  -- El cambio de estado queda en la historia sin que nadie lo escriba: si no,
  -- la unica forma de saber cuando salio a Trimer es mirar un timestamp suelto.
  insert into public.panol_devoluciones_notas (devolucion_id, texto, estado_en_ese_momento, autor_id)
  values (
    p_devolucion_id,
    case
      when p_destino is not null and btrim(p_destino) <> ''
        then format('Pasa a %s · %s', p_estado, btrim(p_destino))
      else format('Pasa a %s', p_estado)
    end,
    v_dev.estado,
    v_uid
  );

  if v_cierra and v_dev.aviso_id is not null then
    update public.compras_avisos
       set estado = 'resuelto',
           resuelto_por = v_uid,
           resuelto_en = now(),
           updated_at = now()
     where id = v_dev.aviso_id
       and estado <> 'resuelto';
  end if;
end;
$function$;
