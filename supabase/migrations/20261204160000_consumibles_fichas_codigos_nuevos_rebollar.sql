-- Consumibles: fichas para los códigos nuevos de la lista de Rebollar del 03/12/2026.
--
-- La lista del 03/12 (20261204140000) trajo 43 códigos sin ficha. Pedido de
-- Ezequiel (04/12): darles ficha. Se hace como el alta del 10/10
-- (20261010190000 + 20261010210000): código y etiqueta = código de Rebollar,
-- nombre de Rebollar + medida, proveedor Rebollar, costo de la lista del 03/12.
-- Rubro, unidad y forma de entrega se copian del producto hermano de la lista
-- (mismo artículo en otra medida); los que no tienen hermano van a mano.
--
--   * 40 fichas nuevas. A los que repiten el nombre de otro producto (los
--     FIX "C", que tienen otro precio, y la manguera Dunlop sin medida) se les
--     agrega el código entre paréntesis, como en 20261010200000.
--   * 2 ya existían sin proveedor y se vinculan en lugar de duplicarse:
--     PISTOLA601 → KA1352 "PISTOLA APLICADORA BREMEN X600" y
--     HEX0044 → KA1353 "Bulon hexagonal AISI304 5/16 X 2 1/2". Su código KA
--     queda como código de barras "codigo-anterior" para que la etiqueta vieja
--     siga leyendo.
--   * B00072 "Barbijo 3 Telas" no se da de alta: es el mismo producto y precio
--     que B007-3TEL. Si se vinculara, la pestaña Precios frenaría por código
--     repetido.

begin;

select set_config('klasea.consumibles_motivo','Alta de códigos nuevos de la lista de Rebollar del 03/12/2026',true);

create temp table _alta (
  material_id uuid, codigo text, descripcion text, alias text, categoria_id uuid, unidad_medida text,
  forma_entrega text, unidad_entrega text, unidad_compra text, factor_compra numeric, factor_precio_lista numeric
) on commit drop;
insert into _alta values
  ('2dd7d7d1-a287-4761-be86-c5f21f2d85d1'::uuid, 'A0003', 'AGUARRAS x 18Lts', null, '9da77e0c-22d0-4937-b1a9-83f5da2170a0'::uuid, 'litro', 'fraccionado', 'litro', 'litro', 18, 18),
  ('2ce5df92-58d6-4678-80e9-5fc1bf1eea2b'::uuid, 'A00061', 'ANTEOJO LIBUS ARGON GRIS', null, '510afa7d-8c14-420f-aaf7-3141fd623693'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('192ecd83-6caa-46c3-9ef5-d3480d487deb'::uuid, 'AB0080100', 'ABRAZ PERF INOX BANDA 12mm 80-100', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('0e8b7980-06f9-4990-83bf-9255a3e79dd2'::uuid, 'AB098106', 'ABRAZ PERF INOX SUPER PRESION 98-106', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('6240276b-4939-4ed4-a3f0-2b1e8637532e'::uuid, 'AUTOFZINC7', 'AUTOFRENANTE ZINCADA 1/2', 'Tuerca autofrenante zincada 1/2', 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('f3836748-ec53-4fcf-b539-bcbe4df8d9e8'::uuid, 'BULONZINC6', 'ALLEN NEGRO 1/2x1 1/2', 'Bulón allen negro 1/2 x 1 1/2', 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('aab2344e-9ddc-4337-909d-3d8b1014ec7d'::uuid, 'C00022', 'CEPILLO DE ALAMBRE C/MANGO', null, '6e8c4ab6-a3d2-45a1-b7b8-a9ed8dc5f7a1'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1, 1),
  ('a399d5b7-17b4-4207-b0b5-421a9e3e4958'::uuid, 'C00262', 'CINTA METRICA EVEL x 3MTS', null, '6e8c4ab6-a3d2-45a1-b7b8-a9ed8dc5f7a1'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('3c69b30b-a520-4254-a949-0fc4e1ee9106'::uuid, 'C0029', 'Cinta papel DobleA AZUL 18mm', null, '0fe948f4-2ca0-410c-b985-f6aa42d56ae3'::uuid, 'rollo', 'unidad', 'rollo', 'unidad', 1.0, 1.0),
  ('c4cefe82-3772-44f3-9cc6-e60f66508548'::uuid, 'D0008', 'Disco de Lija 115mm #80', null, '16b7f20d-dc82-4dbb-a9c2-e1863e18b7a3'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('9e2d9d0c-cfea-428d-8cbf-07601bc487e0'::uuid, 'D0021', 'DISCO DIAMANT TURBO 4,1/2', null, '16b7f20d-dc82-4dbb-a9c2-e1863e18b7a3'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('f6ae2daf-6704-48c8-8cbf-bd02e27680ad'::uuid, 'D00642', 'Disco Corte Secur Tyrolit 350x4x32', null, '16b7f20d-dc82-4dbb-a9c2-e1863e18b7a3'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('4e18cb28-230b-4e05-a63b-9802fed776b8'::uuid, 'EZETA0400', 'BROCA ACERO RAPIDO 4mm', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('fe848861-5e1b-4ad2-b538-980348d21516'::uuid, 'EZETA1200', 'BROCA ACERO RAPIDO 12mm', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('e421b80f-833d-4a80-af66-99e725f153b3'::uuid, 'EZETA1300', 'BROCA ACERO RAPIDO 13mm', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('dd9b6507-907b-43be-b216-2939a06bf88c'::uuid, 'F0006C', '3,5 X 35 FIX (F0006C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('5c93ae21-6104-4afc-8b8d-f00d39dd71ea'::uuid, 'F0007C', '3,5 X 40 FIX (F0007C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('1ff6d3a3-50c9-4dcb-8617-b4c018e52dc0'::uuid, 'F0009C', '4 X 20 FIX (F0009C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('58c7a39e-c2af-400c-a987-6dea5329e447'::uuid, 'F0010C', '4 X 25 FIX (F0010C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('e5c26e3e-8984-4908-8d3d-c9bea5e97513'::uuid, 'F0011C', '4 X 30 FIX (F0011C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('b0c14c58-1d62-4dbc-83a2-ad229dfb5711'::uuid, 'F0013C', '4 X 40 FIX (F0013C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('fbd2928e-a724-43e8-8a35-a29e38a15140'::uuid, 'F0014C', '4 X 45 FIX (F0014C)', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('ac9639f8-caf4-4443-8519-d11369a25301'::uuid, 'G00051', 'GRASA DE LITIO x 1/2 Kg', null, '9da77e0c-22d0-4937-b1a9-83f5da2170a0'::uuid, 'kg', 'unidad', 'kg', 'kg', 0.5, 0.5),
  ('9b577db7-f3c4-41f1-b777-6eb7247a0eeb'::uuid, 'G0011', 'GLADE DESODORANTE AMBIENTE EN AEROSOL', null, '9319613e-f647-433a-ac41-f9412f31d524'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1, 1),
  ('0f877252-47b0-4b29-8ec4-5caab4ea0eb5'::uuid, 'HEX0105', 'Bulon hexagonal AISI304 1/2- 12 x 6"', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('c367c4ef-5453-4263-b49a-1a1d844fa985'::uuid, 'JARRA500', 'Jarra graduada plástica c/tapa 500ml', null, '1d4737a5-0231-4eae-84a2-61a50b7dc9f1'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1, 1),
  ('0317391d-3c53-419d-b9d2-3a30187e47d7'::uuid, 'M0064', 'MECHA WIDIA diam. 6', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('d859b376-6575-4340-b4d5-0b18fb7d814c'::uuid, 'M0065', 'MECHA WIDIA diam. 8', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('c5f912a9-a608-457f-8d13-ae088fa8dbed'::uuid, 'M0066', 'MECHA WIDIA diam. 10', null, 'acb05cd4-8ed9-4086-b6e1-7fe18e2ee8d4'::uuid, 'unidad', 'canje', 'unidad', 'unidad', 1.0, 1.0),
  ('9e0b76e6-5f82-4add-afd3-d2860160ef4c'::uuid, 'MANG004', 'MANG DUNLOP OILPRESS PRES 20 (MANG004)', null, 'a62827c4-5eef-4886-881f-34f02ccc8148'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('cb61c532-4f3a-4053-80d6-eca986d21da0'::uuid, 'MANG007', 'MANG DUNLOP OILPRESS PRES 20 DIAM 25mm x mtr', null, 'a62827c4-5eef-4886-881f-34f02ccc8148'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('79132906-3eb1-4d8d-a865-7e06fd88ab1e'::uuid, 'MANG027', 'MANG CRISTAL HIDROCAR DIAM 12 X 16 x metro', null, 'a62827c4-5eef-4886-881f-34f02ccc8148'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('43222092-a527-40c0-8199-c7f7b9a6f96a'::uuid, 'MANG0421', 'MANG GOMA, TELA Y ALAMBRE DIAM 50mm x METRO', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('4f5a2d74-3373-4ab9-af9b-255cc0442d6a'::uuid, 'MANG0430', 'MANG GOMA, TELA Y ALAMBRE DIAM 90mm x METRO', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('8739ec25-cacc-43d8-97c2-962639864298'::uuid, 'P0024', 'PINTURA 3 EN 1 BLANCO X 4LTS', null, '1d4737a5-0231-4eae-84a2-61a50b7dc9f1'::uuid, 'unidad', 'unidad', 'unidad', 'unidad', 1.0, 1.0),
  ('31631159-df34-41f0-a90a-c9d21b1c1861'::uuid, 'PLACHA0006', 'Arandela chapista AISI304 1/2 X 14 X 39', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('503d751c-ec07-4adf-9c27-f54489d47aa3'::uuid, 'PLANGOMA', 'PLANCHA GOMA SINTETICA 3mm X KG', null, 'a62827c4-5eef-4886-881f-34f02ccc8148'::uuid, 'kg', 'peso', 'kg', 'kg', 1, 1),
  ('2eec25b3-85e6-49ee-8a74-2977b6504549'::uuid, 'TORGOT0019', 'Tornillo cab gota AISI304 5/32 x 3/4', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('4faa1ebe-10b8-4cbb-a7ed-f319b0032e49'::uuid, 'TORGOT0021', 'Tornillo cab gota AISI304 5/32 x 1"', null, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0),
  ('3617af66-8c42-4153-868a-25341ec78cba'::uuid, 'ZINPLA0006', 'PLANA ZINCADA 1/2', 'Arandela plana zincada 1/2', 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'unidad', 'peso', 'unidad', 'unidad', 1.0, 1.0);

do $$
begin
  if exists (select 1 from public.panol_materiales m join _alta a on upper(m.codigo) = upper(a.codigo))
     or exists (select 1 from public.consumibles_config c join _alta a on upper(c.codigo_etiqueta) = upper(a.codigo)) then
    raise exception 'Algún código nuevo ya está usado por otra ficha';
  end if;
  if (select count(*) from public.consumibles_lista_items i join _alta a on a.codigo = i.codigo
       where i.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and i.material_id is null) <> 40 then
    raise exception 'Los renglones de la lista no están como se esperaba';
  end if;
end $$;

insert into public.panol_materiales (id, codigo, descripcion, alias, unidad_medida, categoria_id, proveedor, es_consumible, origen, revisado, activo)
select a.material_id, a.codigo, a.descripcion, a.alias, a.unidad_medida, a.categoria_id, 'Rebollar', true, 'consumibles', true, true
  from _alta a;

insert into public.consumibles_config (
  material_id, codigo_etiqueta, forma_entrega, unidad_entrega, proveedor_nombre, proveedor_codigo,
  unidad_compra, factor_compra, factor_precio_lista, costo_unitario_ars, costo_lista_item_id, costo_actualizado_at
)
select a.material_id, a.codigo, a.forma_entrega, a.unidad_entrega, 'Rebollar', a.codigo,
       a.unidad_compra, a.factor_compra, a.factor_precio_lista,
       round(li.costo_ars / a.factor_precio_lista, 4), li.id, now()
  from _alta a
  join public.consumibles_lista_items li on li.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and li.codigo = a.codigo;

update public.consumibles_lista_items li
   set material_id = a.material_id
  from _alta a
 where li.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and li.codigo = a.codigo and li.material_id is null;

-- ── Las dos fichas que ya existían sin proveedor ────────────────────────────
create temp table _vinculo (codigo text, material_id uuid, categoria_id uuid, forma_entrega text) on commit drop;
insert into _vinculo
select 'PISTOLA601', '3ca122f2-c8a8-498c-834e-494fc7a058f6'::uuid, null::uuid, null::text
union all
select 'HEX0044', c.material_id, 'ee517257-e305-4bfc-9fb7-6b0ae0390e35'::uuid, 'peso'
  from public.consumibles_config c where c.codigo_etiqueta = 'KA1353';

do $$
begin
  if (select count(*) from _vinculo v
        join public.consumibles_config c on c.material_id = v.material_id
       where c.codigo_etiqueta in ('KA1352','KA1353') and c.proveedor_nombre is null and c.costo_lista_item_id is null) <> 2 then
    raise exception 'KA1352/KA1353 no están como se esperaba';
  end if;
end $$;

insert into public.panol_material_codigos_barra (material_id, codigo, etiqueta, activo)
select c.material_id, c.codigo_etiqueta, 'codigo-anterior', true
  from _vinculo v join public.consumibles_config c on c.material_id = v.material_id
 where not exists (select 1 from public.panol_material_codigos_barra b
                    where b.material_id = c.material_id and upper(b.codigo) = upper(c.codigo_etiqueta));

update public.panol_materiales m
   set codigo = v.codigo, proveedor = 'Rebollar', categoria_id = coalesce(v.categoria_id, m.categoria_id)
  from _vinculo v where m.id = v.material_id;

update public.consumibles_config c
   set codigo_etiqueta = v.codigo, proveedor_nombre = 'Rebollar', proveedor_codigo = v.codigo,
       forma_entrega = coalesce(v.forma_entrega, c.forma_entrega),
       unidad_compra = 'unidad', factor_compra = 1, factor_precio_lista = 1,
       costo_unitario_ars = round(li.costo_ars, 4), costo_lista_item_id = li.id, costo_actualizado_at = now()
  from _vinculo v
  join public.consumibles_lista_items li on li.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and li.codigo = v.codigo
 where c.material_id = v.material_id;

update public.consumibles_lista_items li
   set material_id = v.material_id
  from _vinculo v
 where li.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and li.codigo = v.codigo and li.material_id is null;

do $$
begin
  if (select count(*) from public.consumibles_lista_items where lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717' and material_id is null) <> 1 then
    raise exception 'Tiene que quedar sólo B00072 sin ficha';
  end if;
  if (select count(*) from public.consumibles_config c
        join public.consumibles_lista_items i on i.id = c.costo_lista_item_id and i.lista_id = '5062cd47-29a0-4ac9-b8f4-b19651e13717'
       where c.costo_unitario_ars = round(i.costo_ars / c.factor_precio_lista, 4)) <> 644 + 40 + 2 then
    raise exception 'Los costos de la lista del 03/12 no cierran';
  end if;
end $$;

notify pgrst, 'reload schema';
commit;
