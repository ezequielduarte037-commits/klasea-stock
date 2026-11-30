-- Códigos de un solo uso para autorizar en el pañol (30/11/2026).
--
-- Hasta ahora el pañolero autorizaba un retiro sin tarjeta (o dar una
-- tarjeta) con el PIN personal de Técnica, y así el pañol terminaba sabiendo
-- el PIN. Ahora quien autoriza genera un código de 6 números desde Tarjetas
-- NFC y se lo pasa (WhatsApp, teléfono). El pañolero lo escribe en el mismo
-- lugar del PIN: toca el nombre y pone los 6 números. Cada código sirve una
-- sola vez y vence a las 24 horas; se puede anular antes. El PIN personal
-- sigue andando para cuando la persona está en el pañol.

create table if not exists public.tecnica_codigos (
  id uuid primary key default gen_random_uuid(),
  tecnico_id uuid not null references public.profiles(id) on delete cascade,
  codigo text not null check (codigo ~ '^[0-9]{6}$'),
  creado_at timestamptz not null default now(),
  vence_at timestamptz not null,
  usado_at timestamptz,
  autorizacion_id uuid references public.tecnica_autorizaciones(id) on delete set null,
  anulado_at timestamptz
);
create index if not exists tecnica_codigos_tecnico_idx on public.tecnica_codigos(tecnico_id, creado_at desc);
alter table public.tecnica_codigos enable row level security;
revoke all on public.tecnica_codigos from anon, authenticated;

alter table public.tecnica_autorizaciones
  add column if not exists codigo_id uuid references public.tecnica_codigos(id) on delete set null;

-- ── Generar, listar y anular (sólo quien autoriza, sus propios códigos) ────

create or replace function public.tecnica_generar_codigo()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_yo uuid := auth.uid();
  v_hash text;
  v_codigo text;
  v_bytes bytea;
  v_row public.tecnica_codigos;
  v_intento int := 0;
begin
  if v_yo is null then raise exception 'Usuario no autenticado'; end if;
  if not public.es_tecnica_o_admin(v_yo) then
    raise exception 'Sólo quien autoriza retiros puede generar códigos.';
  end if;
  if (select count(*) from public.tecnica_codigos
       where tecnico_id = v_yo and usado_at is null and anulado_at is null and vence_at > now()) >= 30 then
    raise exception 'Tenés 30 códigos sin usar. Anulá alguno antes de generar otro.';
  end if;

  select pin_hash into v_hash from public.tecnica_pines where profile_id = v_yo;
  loop
    v_intento := v_intento + 1;
    if v_intento > 50 then raise exception 'No se pudo generar el código. Probá de nuevo.'; end if;
    v_bytes := extensions.gen_random_bytes(3);
    v_codigo := lpad((((get_byte(v_bytes, 0) << 16) | (get_byte(v_bytes, 1) << 8) | get_byte(v_bytes, 2)) % 1000000)::text, 6, '0');
    continue when v_codigo ~ '^(.)\1{5}$' or v_codigo in ('123456', '654321', '012345', '543210', '123123', '112233');
    continue when v_hash is not null and extensions.crypt(v_codigo, v_hash) = v_hash;
    continue when exists (select 1 from public.tecnica_codigos
                           where tecnico_id = v_yo and codigo = v_codigo and usado_at is null
                             and anulado_at is null and vence_at > now());
    exit;
  end loop;

  insert into public.tecnica_codigos (tecnico_id, codigo, vence_at)
  values (v_yo, v_codigo, now() + interval '24 hours')
  returning * into v_row;
  return jsonb_build_object('id', v_row.id, 'codigo', v_row.codigo, 'vence_at', v_row.vence_at);
end;
$$;
revoke all on function public.tecnica_generar_codigo() from public, anon;
grant execute on function public.tecnica_generar_codigo() to authenticated;

-- Los sin usar (con el número, para volver a mandarlo) y los últimos usados
-- (sin el número, con para qué se usó y qué pañolero lo usó).
create or replace function public.tecnica_mis_codigos()
returns table (
  id uuid, codigo text, creado_at timestamptz, vence_at timestamptz,
  usado_at timestamptz, anulado_at timestamptz, estado text,
  tipo text, empleado text, panolero text
)
language sql
stable
security definer
set search_path = public
as $$
  select * from (
    select c.id,
           case when c.usado_at is null and c.anulado_at is null and c.vence_at > now() then c.codigo end as codigo,
           c.creado_at, c.vence_at, c.usado_at, c.anulado_at,
           case when c.usado_at is not null then 'usado'
                when c.anulado_at is not null then 'anulado'
                when c.vence_at <= now() then 'vencido'
                else 'activo' end as estado,
           a.tipo, e.nombre::text as empleado, p.username::text as panolero
      from public.tecnica_codigos c
      left join public.tecnica_autorizaciones a on a.id = c.autorizacion_id
      left join public.rrhh_empleados e on e.id = a.empleado_id
      left join public.profiles p on p.id = a.actor_id
     where c.tecnico_id = auth.uid()
       and (c.usado_at is null and c.anulado_at is null and c.vence_at > now()
            or c.creado_at > now() - interval '7 days')
  ) x
  order by (x.estado = 'activo') desc, x.creado_at desc
  limit 40;
$$;
revoke all on function public.tecnica_mis_codigos() from public, anon;
grant execute on function public.tecnica_mis_codigos() to authenticated;

create or replace function public.tecnica_anular_codigo(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Usuario no autenticado'; end if;
  update public.tecnica_codigos
     set anulado_at = now()
   where id = p_id and tecnico_id = auth.uid() and usado_at is null and anulado_at is null;
  if not found then
    raise exception 'Ese código ya se usó, venció o no es tuyo.';
  end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.tecnica_anular_codigo(uuid) from public, anon;
grant execute on function public.tecnica_anular_codigo(uuid) to authenticated;

-- ── Quién aparece para autorizar: con PIN o con algún código sin usar ──────

create or replace function public.tecnica_autorizadores()
returns table (id uuid, usuario text)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.username::text
    from public.profiles p
   where public.es_tecnica_o_admin(p.id)
     and coalesce(p.activo, true)
     and (exists (select 1 from public.tecnica_pines t where t.profile_id = p.id)
          or exists (select 1 from public.tecnica_codigos c
                      where c.tecnico_id = p.id and c.usado_at is null
                        and c.anulado_at is null and c.vence_at > now()))
   order by p.username;
$$;

-- ── Autorizar: los 6 números pueden ser el PIN o un código sin usar ────────

create or replace function public.tecnica_autorizar(
  p_tecnico_id uuid,
  p_pin text,
  p_tipo text,
  p_empleado_id uuid default null,
  p_sede text default null,
  p_motivo text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_pin text := btrim(coalesce(p_pin, ''));
  v_hash text;
  v_usuario text;
  v_fallos_actor int;
  v_fallos_tecnico int;
  v_pin_ok boolean := false;
  v_codigo_id uuid;
  v_tiene_codigos boolean;
  v_emp record;
  v_id uuid;
begin
  if v_actor is null then raise exception 'Usuario no autenticado'; end if;
  if not (public.panol_es_operador_solicitudes(v_actor) or public.panol_puede_gestionar_nfc(v_actor)) then
    raise exception 'Sin permiso para pedir autorizaciones.';
  end if;
  if p_tipo not in ('retiro_sin_tarjeta', 'tarjeta') then
    raise exception 'Tipo de autorización inválido.';
  end if;

  select count(*) filter (where actor_id = v_actor),
         count(*) filter (where tecnico_id = p_tecnico_id)
    into v_fallos_actor, v_fallos_tecnico
    from public.tecnica_pin_intentos
   where not ok
     and created_at > now() - interval '15 minutes'
     and (actor_id = v_actor or tecnico_id = p_tecnico_id);
  if v_fallos_actor >= 5 or v_fallos_tecnico >= 8 then
    return jsonb_build_object('ok', false, 'error', 'Demasiados intentos incorrectos. Esperá 15 minutos y probá de nuevo.');
  end if;

  select p.username::text into v_usuario
    from public.profiles p
   where p.id = p_tecnico_id
     and public.es_tecnica_o_admin(p.id)
     and coalesce(p.activo, true);
  if v_usuario is null then
    return jsonb_build_object('ok', false, 'error', 'Esa persona no puede autorizar.');
  end if;

  select t.pin_hash into v_hash from public.tecnica_pines t where t.profile_id = p_tecnico_id;
  select exists (select 1 from public.tecnica_codigos c
                  where c.tecnico_id = p_tecnico_id and c.usado_at is null
                    and c.anulado_at is null and c.vence_at > now())
    into v_tiene_codigos;
  if v_hash is null and not v_tiene_codigos then
    return jsonb_build_object('ok', false, 'error', 'Esa persona no tiene PIN ni códigos sin usar.');
  end if;

  v_pin_ok := v_hash is not null and extensions.crypt(v_pin, v_hash) = v_hash;
  if not v_pin_ok then
    select c.id into v_codigo_id
      from public.tecnica_codigos c
     where c.tecnico_id = p_tecnico_id and c.codigo = v_pin
       and c.usado_at is null and c.anulado_at is null and c.vence_at > now()
     limit 1;
  end if;

  if not v_pin_ok and v_codigo_id is null then
    insert into public.tecnica_pin_intentos (actor_id, tecnico_id, ok) values (v_actor, p_tecnico_id, false);
    if exists (select 1 from public.tecnica_codigos c
                where c.tecnico_id = p_tecnico_id and c.codigo = v_pin
                  and c.creado_at > now() - interval '7 days'
                  and (c.usado_at is not null or c.anulado_at is not null or c.vence_at <= now())) then
      return jsonb_build_object('ok', false,
        'error', 'Ese código ya se usó, venció o lo anularon. Pedí uno nuevo.',
        'restantes', greatest(0, 4 - v_fallos_actor));
    end if;
    return jsonb_build_object('ok', false,
      'error', case when v_hash is null then 'Código incorrecto.' else 'PIN o código incorrecto.' end,
      'restantes', greatest(0, 4 - v_fallos_actor));
  end if;

  if p_tipo = 'retiro_sin_tarjeta' then
    select e.id, e.nombre, coalesce(e.activo, true) activo into v_emp
      from public.rrhh_empleados e where e.id = p_empleado_id;
    if v_emp.id is null then
      return jsonb_build_object('ok', false, 'error', 'Elegí a la persona que retira.');
    end if;
    if not v_emp.activo then
      return jsonb_build_object('ok', false, 'error', v_emp.nombre || ' figura inactivo en RRHH.');
    end if;
  end if;

  -- El código se gasta acá, con la condición repetida: si dos mostradores lo
  -- escriben a la vez, sólo uno lo usa.
  if v_codigo_id is not null then
    update public.tecnica_codigos
       set usado_at = now()
     where id = v_codigo_id and usado_at is null and anulado_at is null and vence_at > now()
    returning id into v_codigo_id;
    if v_codigo_id is null then
      return jsonb_build_object('ok', false, 'error', 'Ese código se acaba de usar. Pedí uno nuevo.');
    end if;
  end if;

  insert into public.tecnica_pin_intentos (actor_id, tecnico_id, ok) values (v_actor, p_tecnico_id, true);
  insert into public.tecnica_autorizaciones (tipo, empleado_id, tecnico_id, actor_id, sede, motivo, codigo_id)
  values (p_tipo, p_empleado_id, p_tecnico_id, v_actor,
          nullif(btrim(coalesce(p_sede, '')), ''), nullif(btrim(coalesce(p_motivo, '')), ''), v_codigo_id)
  returning id into v_id;

  if v_codigo_id is not null then
    update public.tecnica_codigos set autorizacion_id = v_id where id = v_codigo_id;
  end if;

  return jsonb_build_object('ok', true, 'id', v_id, 'tecnico', v_usuario, 'con_codigo', v_codigo_id is not null);
end;
$$;
revoke all on function public.tecnica_autorizar(uuid, text, text, uuid, text, text) from public, anon;
grant execute on function public.tecnica_autorizar(uuid, text, text, uuid, text, text) to authenticated;
