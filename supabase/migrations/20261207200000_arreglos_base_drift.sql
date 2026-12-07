-- Arreglos chicos encontrados al comparar la base con el repo (07/12/2026).
-- 1. registrar_movimiento: la app (Maderas, ajuste de maderas, egreso con lector /scan)
--    la llama con p_recibe, que la función no tenía. Fallaba siempre y la pantalla
--    escribía el stock a mano: leer, sumar y grabar, sin freno de negativo y con
--    riesgo de pisarse dos cargas. Ahora la suma es atómica y frena el negativo.
--    Graba como lo venía haciendo la app: obs, recibe y tipo por defecto (manda el signo).
-- 2. Recordatorio de media hora: había dos tareas que llamaban cada minuto a la
--    misma función (alerta-30min), así que el aviso podía salir doble.
-- 3. panol_set_stock_minimo: la versión del 27/07 (exige perfil) nunca se aplicó.
-- 4. panol_registrar_devolucion de 4 parámetros: sobrecarga vieja sin uso.

drop function if exists public.registrar_movimiento(uuid, integer, text, text, text, text, text);

create or replace function public.registrar_movimiento(
  p_material_id uuid,
  p_delta integer,
  p_usuario text default null,
  p_entregado_por text default null,
  p_obra text default null,
  p_proveedor text default null,
  p_obs text default null,
  p_recibe text default null
)
returns void
language plpgsql
set search_path = public
as $$
declare
  v_nuevo integer;
  v_nombre text;
begin
  if p_material_id is null then
    raise exception 'Falta el material';
  end if;
  if coalesce(p_delta, 0) = 0 then
    raise exception 'La cantidad tiene que ser distinta de cero';
  end if;

  update public.materiales
     set stock_actual = coalesce(stock_actual, 0) + p_delta,
         updated_at = now()
   where id = p_material_id
  returning stock_actual, nombre into v_nuevo, v_nombre;

  if not found then
    raise exception 'Material no encontrado';
  end if;
  if v_nuevo < 0 then
    raise exception 'No alcanza el stock de "%": quedaría en %', v_nombre, v_nuevo
      using hint = 'stock_negativo';
  end if;

  insert into public.movimientos (material_id, delta, usuario, entregado_por, obra, proveedor, recibe, obs)
  values (
    p_material_id,
    p_delta,
    nullif(btrim(p_usuario), ''),
    nullif(btrim(p_entregado_por), ''),
    nullif(btrim(p_obra), ''),
    nullif(btrim(p_proveedor), ''),
    nullif(btrim(p_recibe), ''),
    nullif(btrim(p_obs), '')
  );
end;
$$;

revoke all on function public.registrar_movimiento(uuid, integer, text, text, text, text, text, text) from public, anon;
grant execute on function public.registrar_movimiento(uuid, integer, text, text, text, text, text, text) to authenticated;

select cron.unschedule('recordatorio-wa')
 where exists (select 1 from cron.job where jobname = 'recordatorio-wa');

create or replace function public.panol_set_stock_minimo(
  p_material_id uuid,
  p_stock_minimo numeric
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles%rowtype;
  v_material public.panol_materiales%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Sesión no válida';
  end if;

  select *
  into v_profile
  from public.profiles
  where id = auth.uid();

  if v_profile.id is null or not (
    coalesce(v_profile.is_admin, false)
    or coalesce(v_profile.role in ('admin', 'tecnica', 'compras', 'panol'), false)
  ) then
    raise exception 'No tenés permisos para cambiar el stock mínimo';
  end if;

  if p_stock_minimo is not null and p_stock_minimo < 0 then
    raise exception 'El stock mínimo no puede ser negativo';
  end if;

  update public.panol_materiales
  set stock_minimo = p_stock_minimo
  where id = p_material_id
  returning * into v_material;

  if not found then
    raise exception 'Material no encontrado';
  end if;

  return jsonb_build_object(
    'id', v_material.id,
    'stock_minimo', v_material.stock_minimo
  );
end;
$$;

drop function if exists public.panol_registrar_devolucion(uuid, numeric, text, text);
