-- Devoluciones del pañol: separar lo que SOBRÓ de lo que vino FALLADO (09/12/2026).
--
-- Hasta ahora había un solo camino ("Generar devolución") pensado para material
-- fallado: lo devuelto queda apartado, la obra queda con la cantidad en reclamo
-- y Compras recibe un aviso de prioridad alta. Pero el pañol también lo usaba
-- para lo que sobró ("asignado de más", "no se usó", "no lleva esa parrilla")
-- y eso terminaba:
--   · fuera del stock aunque estaba sano en el estante,
--   · con la obra "reclamando" algo que no necesita,
--   · en la bandeja de Compras esperando una decisión que no hay que tomar.
--
-- Esta migración:
--   1. Estado nuevo 'a_stock' (cerrado): volvió sano y entró al stock.
--   2. panol_devolver_al_stock: desde una salida, lo que sobró vuelve al stock
--      libre de la sede en el acto. Sin reclamo en la obra ni aviso a Compras.
--   3. panol_devolucion_entra_al_stock: cierra una devolución abierta metiendo
--      el material al stock. Sirve para corregir las que se cargaron como falla
--      siendo sobrantes ('a_stock'), y para "volvió reparado" / "llegó el
--      reemplazo" cuando el material vuelve al estante (apartado para la obra
--      o libre). Antes esos cierres bajaban el reclamo pero el material nunca
--      volvía a figurar en el pañol.
--   4. La vista del panel suma el renglón de stock y la sede.

begin;

-- ── 1. Estado y vínculo con el renglón de stock ───────────────────────────
alter table public.panol_devoluciones drop constraint if exists panol_devoluciones_estado_check;
alter table public.panol_devoluciones add constraint panol_devoluciones_estado_check
  check (estado in (
    'devuelto', 'en_reparacion', 'esperando_reposicion',
    'reparado', 'repuesto', 'nota_credito', 'rechazado', 'descartado',
    'a_stock'
  ));

alter table public.panol_devoluciones
  add column if not exists stock_snapshot_id uuid
    references public.panol_obra_materiales_snapshot(id) on delete set null;
alter table public.panol_devoluciones
  add column if not exists stock_sede text;

comment on column public.panol_devoluciones.stock_snapshot_id is
  'Renglón de stock que se creó cuando el material volvió sano al pañol (sobrante, reparado o reemplazo).';

-- ── Renglón de stock (interno) ────────────────────────────────────────────
-- Mismo renglón que arma panol_ingresar_stock_general: cuenta como stock en
-- rowCountsAsStock (source stock_general, en_panol, recibido). Con obra queda
-- apartado para esa obra; sin obra, libre.
create or replace function public.panol_devolucion_renglon_stock(
  p_origen_id uuid,
  p_material_id uuid,
  p_descripcion text,
  p_cantidad numeric,
  p_unidad text,
  p_sede text,
  p_obra_id uuid,
  p_nota text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_origen public.panol_obra_materiales_snapshot%rowtype;
  v_material public.panol_materiales%rowtype;
  v_id uuid;
begin
  if p_origen_id is not null then
    select * into v_origen from public.panol_obra_materiales_snapshot where id = p_origen_id;
  end if;
  if p_material_id is not null then
    select * into v_material from public.panol_materiales where id = p_material_id;
  end if;

  insert into public.panol_obra_materiales_snapshot (
    obra_id, material_id, descripcion, codigo, cantidad, unidad, proveedor,
    rubro, tipo, tipo_label, precio_unitario, moneda, notas, source, estado,
    recepcion_estado, recepcion_updated_at, stock_sede, stock_nota, es_adicional
  ) values (
    p_obra_id,
    p_material_id,
    coalesce(nullif(btrim(coalesce(p_descripcion, '')), ''), v_material.descripcion, v_origen.descripcion),
    coalesce(v_origen.codigo, v_material.codigo),
    p_cantidad,
    coalesce(nullif(btrim(coalesce(p_unidad, '')), ''), v_origen.unidad, v_material.unidad_medida, 'unidad'),
    coalesce(nullif(btrim(coalesce(v_origen.proveedor, '')), ''), nullif(btrim(coalesce(v_material.proveedor, '')), '')),
    v_origen.rubro,
    case when p_obra_id is not null then 'ingreso_obra' else 'stock_general' end,
    case when p_obra_id is not null then 'Devuelto al pañol para la obra' else 'Devuelto al pañol' end,
    coalesce(v_origen.precio_unitario, v_material.precio_unitario),
    coalesce(v_origen.moneda, v_material.moneda),
    nullif(btrim(coalesce(p_nota, '')), ''),
    'stock_general',
    'en_panol',
    'recibido',
    now(),
    p_sede,
    nullif(btrim(coalesce(p_nota, '')), ''),
    false
  )
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function public.panol_devolucion_renglon_stock(uuid, uuid, text, numeric, text, text, uuid, text) from public, anon, authenticated;

-- ── 2. Sobrante desde una salida ──────────────────────────────────────────
create or replace function public.panol_devolver_al_stock(
  p_snapshot_id uuid,
  p_cantidad numeric,
  p_motivo text default 'sobrante',
  p_detalle text default null,
  p_sede text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_snap public.panol_obra_materiales_snapshot%rowtype;
  v_obra_codigo text;
  v_motivo text;
  v_detalle text := nullif(btrim(coalesce(p_detalle, '')), '');
  v_sede text;
  v_salio numeric;
  v_ya numeric;
  v_stock uuid;
  v_dev uuid;
  v_nota text;
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if coalesce(p_cantidad, 0) <= 0 then
    raise exception 'La cantidad que vuelve tiene que ser mayor a cero';
  end if;

  v_motivo := case when p_motivo = 'no_corresponde' then 'no_corresponde' else 'sobrante' end;

  select * into v_snap from public.panol_obra_materiales_snapshot where id = p_snapshot_id;
  if not found then
    raise exception 'No se encontró la salida de origen';
  end if;
  if not (
    lower(coalesce(v_snap.estado, '')) = 'egresado'
    or lower(coalesce(v_snap.source, '')) like 'egreso%'
  ) then
    raise exception 'Sólo puede volver algo que salió del pañol';
  end if;
  if concat_ws(' ', v_snap.notas, v_snap.egreso_nota, v_snap.source, v_snap.stock_nota) ilike '%[anulado]%' then
    raise exception 'Esa salida está anulada: no salió nada que pueda volver';
  end if;

  -- No puede volver más de lo que salió, contando lo que ya volvió antes.
  v_salio := abs(coalesce(nullif(v_snap.cantidad_egresada, 0), v_snap.cantidad, 0));
  select coalesce(sum(cantidad), 0) into v_ya
    from public.panol_devoluciones where snapshot_id = p_snapshot_id;
  if p_cantidad > v_salio - v_ya + 0.0005 then
    raise exception 'De esa salida pueden volver como máximo % (salieron %, ya volvieron %)',
      trim(to_char(greatest(v_salio - v_ya, 0), 'FM999999990.###')),
      trim(to_char(v_salio, 'FM999999990.###')),
      trim(to_char(v_ya, 'FM999999990.###'));
  end if;

  v_sede := coalesce(nullif(btrim(coalesce(p_sede, '')), ''), v_snap.stock_sede);
  if v_sede is null then
    raise exception 'Elegí a qué pañol vuelve';
  end if;
  if not (public.is_panol_manager(v_uid) or public.can_receive_envio(v_sede, v_uid)) then
    raise exception 'Sin permiso para ingresar stock en %', v_sede;
  end if;

  select codigo into v_obra_codigo from public.produccion_obras where id = v_snap.obra_id;

  v_nota := concat_ws(' · ',
    case when v_obra_codigo is null then 'Volvió de una salida' else 'Volvió de ' || v_obra_codigo end,
    case v_motivo when 'no_corresponde' then 'no era lo que se pidió' else 'sobró' end,
    v_detalle
  );

  v_stock := public.panol_devolucion_renglon_stock(
    p_snapshot_id, v_snap.material_id, v_snap.descripcion, p_cantidad, v_snap.unidad, v_sede, null, v_nota
  );

  insert into public.panol_devoluciones (
    material_id, descripcion, cantidad, unidad,
    snapshot_id, obra_id, retirado_por,
    motivo, detalle, estado, responsable, registrado_por,
    decidido_at, decidido_por, cerrado_at, stock_snapshot_id, stock_sede
  ) values (
    v_snap.material_id, v_snap.descripcion, p_cantidad, v_snap.unidad,
    p_snapshot_id, v_snap.obra_id, v_snap.retirado_por,
    v_motivo, v_detalle, 'a_stock', 'sin_definir', v_uid,
    now(), v_uid, now(), v_stock, v_sede
  )
  returning id into v_dev;

  insert into public.panol_devoluciones_notas (devolucion_id, texto, estado_en_ese_momento, autor_id)
  values (v_dev, format('Volvió al stock de %s', v_sede), 'a_stock', v_uid);

  return v_dev;
end;
$$;

comment on function public.panol_devolver_al_stock(uuid, numeric, text, text, text) is
  'Lo que sobró de una salida vuelve al stock libre de la sede. No abre reclamo en la obra ni avisa a Compras.';

grant execute on function public.panol_devolver_al_stock(uuid, numeric, text, text, text) to authenticated;

-- ── 3. Una devolución abierta entra al stock ──────────────────────────────
-- p_estado:
--   a_stock   era un sobrante cargado como falla: vuelve libre.
--   reparado  volvió del taller.
--   repuesto  llegó el reemplazo.
-- p_para_obra (sólo reparado/repuesto): queda apartado para la obra de la
-- devolución, listo para retirarlo de nuevo. Si no, libre.
create or replace function public.panol_devolucion_entra_al_stock(
  p_devolucion_id uuid,
  p_estado text,
  p_sede text default null,
  p_para_obra boolean default false,
  p_notas text default null,
  p_motivo text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_dev public.panol_devoluciones%rowtype;
  v_snap public.panol_obra_materiales_snapshot%rowtype;
  v_obra_codigo text;
  v_sede text;
  v_obra uuid;
  v_stock uuid;
  v_nota text;
  v_notas text := nullif(btrim(coalesce(p_notas, '')), '');
begin
  if v_uid is null then
    raise exception 'Usuario no autenticado';
  end if;
  if p_estado not in ('a_stock', 'reparado', 'repuesto') then
    raise exception 'Estado inválido: %', p_estado;
  end if;

  select * into v_dev from public.panol_devoluciones where id = p_devolucion_id for update;
  if not found then
    raise exception 'Devolución inexistente';
  end if;
  if v_dev.estado not in ('devuelto', 'en_reparacion', 'esperando_reposicion') then
    raise exception 'Esa devolución ya está cerrada';
  end if;

  if v_dev.snapshot_id is not null then
    select * into v_snap from public.panol_obra_materiales_snapshot where id = v_dev.snapshot_id;
  end if;

  v_sede := coalesce(nullif(btrim(coalesce(p_sede, '')), ''), v_snap.stock_sede);
  if v_sede is null then
    raise exception 'Elegí a qué pañol vuelve';
  end if;
  if not (public.is_panol_manager(v_uid) or public.can_receive_envio(v_sede, v_uid)) then
    raise exception 'Sin permiso para ingresar stock en %', v_sede;
  end if;

  v_obra := case when p_estado <> 'a_stock' and coalesce(p_para_obra, false) then v_dev.obra_id end;
  select codigo into v_obra_codigo from public.produccion_obras where id = v_dev.obra_id;

  v_nota := concat_ws(' · ',
    case p_estado
      when 'a_stock' then case when v_obra_codigo is null then 'Volvió de una salida' else 'Volvió de ' || v_obra_codigo end || ' · era sobrante'
      when 'reparado' then 'Volvió reparado'
      else 'Llegó el reemplazo'
    end,
    case when v_obra is not null and v_obra_codigo is not null then 'para ' || v_obra_codigo end,
    v_notas
  );

  v_stock := public.panol_devolucion_renglon_stock(
    v_dev.snapshot_id, v_dev.material_id, v_dev.descripcion, v_dev.cantidad, v_dev.unidad, v_sede, v_obra, v_nota
  );

  update public.panol_devoluciones
     set estado = p_estado,
         motivo = case
           when p_estado = 'a_stock' and motivo not in ('sobrante', 'no_corresponde')
             then coalesce(case when p_motivo in ('sobrante', 'no_corresponde') then p_motivo end, 'sobrante')
           when p_estado = 'a_stock' and p_motivo in ('sobrante', 'no_corresponde') then p_motivo
           else motivo end,
         notas = coalesce(v_notas, notas),
         decidido_at = coalesce(decidido_at, now()),
         decidido_por = coalesce(decidido_por, v_uid),
         cerrado_at = now(),
         stock_snapshot_id = v_stock,
         stock_sede = v_sede,
         updated_at = now()
   where id = p_devolucion_id;

  -- Volvió sano: la obra deja de tener esa cantidad en reclamo.
  if v_dev.snapshot_id is not null then
    update public.panol_obra_materiales_snapshot
       set cantidad_en_reclamo = greatest(0, coalesce(cantidad_en_reclamo, 0) - v_dev.cantidad),
           updated_at = now()
     where id = v_dev.snapshot_id;
  end if;

  insert into public.panol_devoluciones_notas (devolucion_id, texto, estado_en_ese_momento, autor_id)
  values (
    p_devolucion_id,
    format('%s · entra al stock de %s%s',
      case p_estado when 'a_stock' then 'Era sobrante' when 'reparado' then 'Volvió reparado' else 'Llegó el reemplazo' end,
      v_sede,
      case when v_obra is not null and v_obra_codigo is not null then ' para ' || v_obra_codigo else '' end),
    v_dev.estado,
    v_uid
  );

  if v_dev.aviso_id is not null then
    update public.compras_avisos
       set estado = 'resuelto',
           resuelto_por = v_uid,
           resuelto_en = now(),
           updated_at = now()
     where id = v_dev.aviso_id
       and estado <> 'resuelto';
  end if;

  return v_stock;
end;
$$;

comment on function public.panol_devolucion_entra_al_stock(uuid, text, text, boolean, text, text) is
  'Cierra una devolución abierta metiendo el material al stock: era sobrante (libre), volvió reparado o llegó el reemplazo (libre o apartado para la obra).';

grant execute on function public.panol_devolucion_entra_al_stock(uuid, text, text, boolean, text, text) to authenticated;

-- ── 4. Vista del panel ────────────────────────────────────────────────────
-- Igual que la anterior más el renglón de stock y la sede (al final: create or
-- replace view sólo deja agregar columnas al final).
create or replace view public.panol_devoluciones_panel
with (security_invoker = true) as
select
  d.id,
  d.material_id,
  d.descripcion,
  d.cantidad,
  d.unidad,
  d.snapshot_id,
  d.obra_id,
  d.empleado_id,
  d.retirado_por,
  d.motivo,
  d.detalle,
  d.estado,
  d.proveedor_id,
  d.destino,
  d.devuelto_at,
  d.decidido_at,
  d.salida_at,
  d.cerrado_at,
  d.registrado_por,
  d.decidido_por,
  d.aviso_id,
  d.notas,
  d.created_at,
  d.updated_at,
  d.responsable,
  d.destino_tipo,
  d.costo_reparacion,
  o.codigo as obra_codigo,
  pr.nombre as proveedor_nombre,
  m.codigo as material_codigo,
  m.precio_unitario,
  m.moneda,
  round(coalesce(m.precio_unitario, 0::numeric) * d.cantidad, 2) as valor_estimado,
  case
    when d.responsable = 'proveedor' then round(coalesce(m.precio_unitario, 0::numeric) * d.cantidad, 2)
    else 0::numeric
  end as valor_reclamable,
  extract(day from now() - d.devuelto_at)::integer as dias_desde_devolucion,
  case
    when d.salida_at is not null and d.cerrado_at is null then extract(day from now() - d.salida_at)::integer
    else null::integer
  end as dias_afuera,
  extract(day from now() - greatest(d.updated_at, d.devuelto_at))::integer as dias_sin_movimiento,
  coalesce(n.total, 0::bigint)::integer as notas_count,
  n.ultima_nota,
  n.ultima_nota_at,
  quien_registro.username as registrado_por_nombre,
  quien_decidio.username as decidido_por_nombre,
  d.stock_snapshot_id,
  d.stock_sede
from public.panol_devoluciones d
  left join public.produccion_obras o on o.id = d.obra_id
  left join public.panol_proveedores pr on pr.id = d.proveedor_id
  left join public.panol_materiales m on m.id = d.material_id
  left join public.profiles quien_registro on quien_registro.id = d.registrado_por
  left join public.profiles quien_decidio on quien_decidio.id = d.decidido_por
  left join lateral (
    select count(*) as total,
           (array_agg(x.texto order by x.created_at desc))[1] as ultima_nota,
           max(x.created_at) as ultima_nota_at
      from public.panol_devoluciones_notas x
     where x.devolucion_id = d.id
  ) n on true;

grant select on public.panol_devoluciones_panel to authenticated;

commit;
