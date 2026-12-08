-- Uso de pantallas: qué abre cada persona, por día.
--
-- Para decidir qué compactar u ocultar con datos y no a ojo (08/12/2026).
-- Una fila por día, persona, pantalla y pestaña: se suman las visitas y los
-- segundos con la pestaña del navegador a la vista. No guarda qué se cargó ni
-- qué se miró adentro, sólo la pantalla.
--
-- Es aparte de admin_activity_*, que sigue a la cuenta "admin" y tiene otro fin.

create table if not exists public.uso_pantallas (
  dia date not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  ruta text not null,
  tab text not null default '',
  visitas integer not null default 0,
  segundos integer not null default 0,
  primera_at timestamptz not null default now(),
  ultima_at timestamptz not null default now(),
  primary key (dia, user_id, ruta, tab)
);

comment on table public.uso_pantallas is
  'Uso de pantallas por día, persona, ruta y pestaña. Lo escribe registrar_uso_pantalla(); sirve para decidir qué se usa de verdad.';

create index if not exists uso_pantallas_ruta_idx on public.uso_pantallas (ruta, tab, dia);

alter table public.uso_pantallas enable row level security;

-- Sólo lee quien ya puede leer la actividad de la cuenta admin. Nadie escribe
-- directo: pasa por la función.
drop policy if exists uso_pantallas_lectura on public.uso_pantallas;
create policy uso_pantallas_lectura on public.uso_pantallas
  for select to authenticated
  using (public.can_read_admin_activity());

revoke all on public.uso_pantallas from anon, authenticated;
grant select on public.uso_pantallas to authenticated;

create or replace function public.registrar_uso_pantalla(
  p_ruta text,
  p_tab text default null,
  p_visita boolean default true,
  p_segundos integer default 0
)
returns boolean
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_user uuid := auth.uid();
  v_ruta text := nullif(left(trim(coalesce(p_ruta, '')), 120), '');
  v_tab text := left(trim(coalesce(p_tab, '')), 60);
  v_visitas integer := case when coalesce(p_visita, false) then 1 else 0 end;
  -- Un envío nunca suma más de una hora: una pestaña olvidada no infla el uso.
  v_segundos integer := least(greatest(coalesce(p_segundos, 0), 0), 3600);
begin
  if v_user is null or v_ruta is null then
    return false;
  end if;
  if v_visitas = 0 and v_segundos = 0 then
    return false;
  end if;

  insert into public.uso_pantallas as u (dia, user_id, ruta, tab, visitas, segundos)
  values ((now() at time zone 'America/Argentina/Buenos_Aires')::date, v_user, v_ruta, v_tab, v_visitas, v_segundos)
  on conflict (dia, user_id, ruta, tab) do update set
    visitas = u.visitas + excluded.visitas,
    segundos = u.segundos + excluded.segundos,
    ultima_at = now();

  return true;
end;
$function$;

revoke all on function public.registrar_uso_pantalla(text, text, boolean, integer) from public, anon;
grant execute on function public.registrar_uso_pantalla(text, text, boolean, integer) to authenticated;
