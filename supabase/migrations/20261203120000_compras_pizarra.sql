-- Pizarra de Compras (03/12/2026, pedido de Ezequiel): lo mismo que Fechas de
-- Obras, pero con proveedores y rubros. Cada barco es una fila, cada proveedor
-- o rubro una columna, y la fecha de pedido sale del desmolde más las semanas
-- de esa columna en la línea del barco. Compras marca cada casillero
-- (cotizando, pedido, recibido, no va) y lo vencido queda en rojo hasta que
-- alguien lo resuelva. Se imprime para el corcho.
--
-- Son tablas nuevas, aparte de las del calendario de ítems estándar: la
-- pizarra se arma a medida (cualquier proveedor o rubro, alcance por línea).
begin;
set local lock_timeout = '5s';

-- Columnas de la pizarra: un proveedor o un rubro.
create table if not exists public.compras_pizarra_columnas (
  id uuid primary key default gen_random_uuid(),
  nombre text not null check (btrim(nombre) <> ''),
  corto text,
  tipo text not null default 'rubro' check (tipo in ('proveedor', 'rubro')),
  -- null = todas las líneas; si no, sólo esas ('52', '55', '37 GTX'…).
  lineas text[],
  orden integer not null default 0,
  activo boolean not null default true,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

-- Semana de pedido desde el desmolde (−4 = un mes antes). linea '*' = todas.
create table if not exists public.compras_pizarra_semanas (
  columna_id uuid not null references public.compras_pizarra_columnas(id) on delete cascade,
  linea text not null check (btrim(linea) <> ''),
  semana numeric(5,1) not null check (semana between -52 and 104),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (columna_id, linea)
);

-- Estado de cada casillero (barco × columna). Sin fila = pendiente.
create table if not exists public.compras_pizarra_estados (
  obra_id uuid not null references public.produccion_obras(id) on delete cascade,
  columna_id uuid not null references public.compras_pizarra_columnas(id) on delete cascade,
  estado text not null check (estado in ('cotizando', 'pedido', 'recibido', 'no_va')),
  fecha_pedido date,
  fecha_llegada date,
  nota text,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (obra_id, columna_id)
);

do $$
declare t text;
begin
  foreach t in array array['compras_pizarra_columnas', 'compras_pizarra_semanas', 'compras_pizarra_estados'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "pizarra lectura" on public.%I', t);
    execute format('create policy "pizarra lectura" on public.%I for select to authenticated using (true)', t);
    execute format('drop policy if exists "pizarra escritura" on public.%I', t);
    execute format('create policy "pizarra escritura" on public.%I for all to authenticated using (public.compras_puede_planificar(auth.uid())) with check (public.compras_puede_planificar(auth.uid()))', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('drop trigger if exists trg_%s_touch on public.%I', t, t);
    execute format('create trigger trg_%s_touch before insert or update on public.%I for each row execute function public.compras_calendario_touch()', t, t);
  end loop;
end $$;

-- Para que la pizarra se actualice sola en todas las pantallas.
do $$
declare t text;
begin
  foreach t in array array['compras_pizarra_columnas', 'compras_pizarra_semanas', 'compras_pizarra_estados'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- Columnas de partida: los rubros del calendario de Compras (sin laminación ni
-- maderas, que van por su circuito) y los dos proveedores con semana propia,
-- ordenados de lo que se pide antes a lo que se pide después. Mecánica a −10
-- (va a Tornería) y Herrería a −6, como pidió Ezequiel el mismo día.
insert into public.compras_pizarra_columnas (nombre, corto, tipo, orden)
select v.nombre, v.corto, v.tipo, v.orden
from (values
  ('Vidrios', 'Vidrios', 'rubro', 1),
  ('Trimer', 'Trimer', 'proveedor', 4),
  ('Mecánica', 'Mecánica', 'rubro', 2),
  ('Electricidad', 'Electricidad', 'rubro', 5),
  ('Fijaciones', 'Fijaciones', 'rubro', 6),
  ('Baron', 'Baron', 'proveedor', 7),
  ('Broncería', 'Broncería', 'rubro', 8),
  ('Sanitarios', 'Sanitarios', 'rubro', 9),
  ('Herrería', 'Herrería', 'rubro', 3),
  ('Carpintería y alistamiento', 'Carpintería', 'rubro', 10),
  ('Herrajes', 'Herrajes', 'rubro', 11),
  ('Electrónica', 'Electrónica', 'rubro', 12),
  ('Griferías', 'Griferías', 'rubro', 13),
  ('Electrodomésticos', 'Electrodom.', 'rubro', 14)
) as v(nombre, corto, tipo, orden)
where not exists (select 1 from public.compras_pizarra_columnas);

insert into public.compras_pizarra_semanas (columna_id, linea, semana)
select c.id, '*', v.semana
from public.compras_pizarra_columnas c
join (values
  ('Vidrios', -13), ('Trimer', -4), ('Mecánica', -10), ('Electricidad', -1),
  ('Fijaciones', -1), ('Baron', 0), ('Broncería', 0), ('Sanitarios', 0),
  ('Herrería', -6), ('Carpintería y alistamiento', 4), ('Herrajes', 4),
  ('Electrónica', 5), ('Griferías', 5), ('Electrodomésticos', 6)
) as v(nombre, semana) on v.nombre = c.nombre
on conflict (columna_id, linea) do nothing;

commit;
