-- Línea 43T (K43 Tender) entra oficialmente a las listas de los barcos (10/12/2026).
--
-- Arranca con la matriz vacía: se carga a mano desde Listas de compras.
--
-- La línea de producción se llamaba "K43 Tender". Las funciones que sacan el
-- modelo de la obra (panol_modelo_de_obra y sus equivalentes en la app) quitan
-- la K y los espacios, así que "K43 Tender" daba "43TENDER" y la obra 43T-1 no
-- encontraba su matriz. Con el nombre "K43T", igual que K37/K52/K55, todas dan
-- "43T" sin tocarlas.

begin;

update public.lineas_produccion
   set nombre = 'K43T'
 where id = '9b9992ff-a294-4884-8756-2562fef52714';

update public.produccion_obras
   set linea_nombre = 'K43T'
 where linea_id = '9b9992ff-a294-4884-8756-2562fef52714';

-- Orden por eslora: 37, 43T, 52, 55.
insert into public.panol_lineas (codigo, nombre, orden, activa)
values ('43T', 'K43T', 2, true)
on conflict (codigo) do update set nombre = excluded.nombre, orden = excluded.orden, activa = true;
update public.panol_lineas set orden = 3 where codigo = '52';
update public.panol_lineas set orden = 4 where codigo = '55';

alter table public.panol_material_modelo drop constraint panol_material_modelo_modelo_check;
alter table public.panol_material_modelo add constraint panol_material_modelo_modelo_check
  check (modelo = any (array['37'::text, '43T'::text, '52'::text, '55'::text]));

alter table public.panol_conjuntos drop constraint panol_conjuntos_modelo_check;
alter table public.panol_conjuntos add constraint panol_conjuntos_modelo_check
  check (modelo = any (array['37'::text, '43T'::text, '52'::text, '55'::text]));

-- panol_cosechar_candidatos sólo reconocía obras 37/52/55 por el prefijo del
-- código. Se agrega 43T en las cuatro listas sin reescribir la función entera.
do $$
declare
  v_def text;
begin
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'panol_cosechar_candidatos';
  if v_def is null then return; end if;
  v_def := replace(v_def, $q$in ('37','52','55')$q$, $q$in ('37','43T','52','55')$q$);
  execute v_def;
end $$;

commit;
