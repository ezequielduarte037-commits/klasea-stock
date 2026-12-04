-- Consumibles: precios de Rebollar de la "Lista Klase" del 03/12/2026 (PDF).
--
-- Es una lista corta (63 renglones) con lo que más usa el astillero. Se cruzó
-- por descripción con la lista vigente cargada (08/10, con los cambios del
-- 20/10 y del 29/10 que ya estaban aplicados): 46 precios cambian, 23 quedan
-- igual. Se respeta la moneda y condición de cada renglón (+IVA o Final con
-- remito); en USD se compara en dólares y el costo en pesos sale con el dólar
-- de la lista (1.540), como el resto de la lista.
--
-- Se actualiza el precio del renglón y el costo por unidad de entrega de la
-- ficha (costo / factor_precio_lista). Los movimientos ya registrados conservan
-- su costo: no se revaloriza el pasado.
--
--   D00041      Disco de Lija 115mm #24            USD        1,11 →        0,58  (-47.7%)
--   D0007       Disco de Lija 115mm #60            USD        0,86 →        0,48  (-44.2%)
--   D0005       Disco de Lija 115mm #36            USD        0,99 →        0,57  (-42.4%)
--   D0013       Disco de Lija 180mm #36            USD        1,77 →        1,26  (-28.8%)
--   D0012       Disco de Lija 180mm #24            USD        1,79 →        1,34  (-25.1%)
--   L0066       LIJA IMPORTADA NO PAST #180        USD        0,35 →        0,30  (-14.3%)
--   L0067       LIJA IMPORTADA NO PAST #220        USD        0,35 →        0,30  (-14.3%)
--   L0068       LIJA IMPORTADA NO PAST #240        USD        0,35 →        0,30  (-14.3%)
--   L0069       LIJA IMPORTADA NO PAST #280        USD        0,35 →        0,30  (-14.3%)
--   L0070       LIJA IMPORTADA NO PAST #320        USD        0,35 →        0,30  (-14.3%)
--   L0072       LIJA IMPORTADA NO PAST #400        USD        0,35 →        0,30  (-14.3%)
--   L0062       LIJA IMPORTADA NO PAST #80         USD        0,35 →        0,32  (-8.6%)
--   L0063       LIJA IMPORTADA NO PAST #100        USD        0,35 →        0,32  (-8.6%)
--   L0064       LIJA IMPORTADA NO PAST #120        USD        0,35 →        0,32  (-8.6%)
--   L0065       LIJA IMPORTADA NO PAST #150        USD        0,35 →        0,32  (-8.6%)
--   D000111     DILUYENTE x Lt                     USD        2,20 →        2,19  (-0.5%)
--   C0034       Cinta DobleA #988 18mm x 50mts     ARS    2.059,20 →    2.100,00  (+2.0%)
--   C0031       Cinta papel DobleA VERDE 18mm      ARS    2.038,40 →    2.079,00  (+2.0%)
--   C0032       Cinta papel DobleA VERDE 48mm      ARS    5.287,36 →    5.393,00  (+2.0%)
--   C0037       Cinta DobleA #988 48mm x 50mts     ARS    5.423,60 →    5.532,00  (+2.0%)
--   L0008       LIJA AL AGUA AA #80                ARS      580,78 →      592,39  (+2.0%)
--   L0011       LIJA AL AGUA AA #150               ARS      580,78 →      592,39  (+2.0%)
--   L0012       LIJA AL AGUA AA#180                ARS      580,78 →      592,39  (+2.0%)
--   L0013       LIJA AL AGUA AA #220               ARS      580,78 →      592,39  (+2.0%)
--   L0014       LIJA AL AGUA AA #240               ARS      580,78 →      592,39  (+2.0%)
--   L0015       LIJA AL AGUA AA #280               ARS      580,78 →      592,39  (+2.0%)
--   L0016       LIJA AL AGUA AA #320               ARS      580,78 →      592,39  (+2.0%)
--   L0017       LIJA AL AGUA AA #360               ARS      580,78 →      592,39  (+2.0%)
--   L0018       LIJA AL AGUA AA #400               ARS      580,78 →      592,39  (+2.0%)
--   L0019       LIJA AL AGUA AA #600               ARS      580,78 →      592,39  (+2.0%)
--   L0041       Lija en rollo 0,12x45mts #80       ARS  104.407,20 →  106.495,00  (+2.0%)
--   L0038       Lija en rollo 0,12x45mts #40       ARS  137.643,46 →  140.396,00  (+2.0%)
--   L0040       Lija en rollo 0,12x45mts #60       ARS  113.979,60 →  116.259,00  (+2.0%)
--   L0042       Lija en rollo 0,12x45mts #100      ARS   94.854,00 →   96.751,00  (+2.0%)
--   L0020       LIJA A/AGUA AA MICROGRANO#1000     ARS      905,84 →      923,96  (+2.0%)
--   L0021       LIJA A/AGUA AA MICROGRANO#1200     ARS      905,84 →      923,96  (+2.0%)
--   L0022       LIJA A/AGUA AA MICROGRANO#1500     ARS      905,84 →      923,96  (+2.0%)
--   L0023       LIJA A/AGUA AA MICROGRANO#2000     ARS    1.334,93 →    1.361,63  (+2.0%)
--   L0037       Lija en rollo 0,12x45mts #36       ARS  151.825,20 →  154.862,00  (+2.0%)
--   S00008      SELLADOR SILOC PU52 X 310ml        ARS   22.044,35 →   22.706,00  (+3.0%)
--   R0036       RODILLO EPOXI Nro 17 DIAM 40       ARS    1.260,00 →    1.309,00  (+3.9%)
--   P0043       POXIPOL MEDIANO x 70ml             ARS   13.233,45 →   13.763,00  (+4.0%)
--   P0001       PAÑO LUSTRE PICO ROJO              ARS    8.858,00 →    9.375,00  (+5.8%)
--   P0041GRIS   POXIPOL 700ml GRIS                 ARS   80.788,58 →   86.444,00  (+7.0%)
--   P0041TRANS  POXIPOL 700ml TRANSPARENTE         ARS   80.788,58 →   86.444,00  (+7.0%)
--   G0008       Guantes de latex x 100             ARS    5.400,00 →    6.000,00  (+11.1%)
--
-- No se tocan: los productos del PDF que no están en el catálogo (lija al agua
-- importada y Klingspor, lija no past Klingspor, diluyente de cemento contacto
-- y de limpieza en tambor, discos 115 #80 y 180 #60/#80, rollo Doble A #120)
-- ni "Rodillo Nº10", que no tiene par claro.

begin;

select set_config('klasea.consumibles_motivo','Precios de Rebollar, Lista Klase del 03/12/2026',true);

create temp table _nuevos (codigo text primary key, precio_antes numeric, precio numeric) on commit drop;
insert into _nuevos values
  ('D00041', 1.11, 0.58),
  ('D0007', 0.86, 0.48),
  ('D0005', 0.99, 0.57),
  ('D0013', 1.77, 1.26),
  ('D0012', 1.79, 1.34),
  ('L0066', 0.35, 0.3),
  ('L0067', 0.35, 0.3),
  ('L0068', 0.35, 0.3),
  ('L0069', 0.35, 0.3),
  ('L0070', 0.35, 0.3),
  ('L0072', 0.35, 0.3),
  ('L0062', 0.35, 0.32),
  ('L0063', 0.35, 0.32),
  ('L0064', 0.35, 0.32),
  ('L0065', 0.35, 0.32),
  ('D000111', 2.2, 2.19),
  ('C0034', 2059.2, 2100),
  ('C0031', 2038.4, 2079),
  ('C0032', 5287.36, 5393),
  ('C0037', 5423.6, 5532),
  ('L0008', 580.777392, 592.39),
  ('L0011', 580.777392, 592.39),
  ('L0012', 580.777392, 592.39),
  ('L0013', 580.777392, 592.39),
  ('L0014', 580.777392, 592.39),
  ('L0015', 580.777392, 592.39),
  ('L0016', 580.777392, 592.39),
  ('L0017', 580.777392, 592.39),
  ('L0018', 580.777392, 592.39),
  ('L0019', 580.777392, 592.39),
  ('L0041', 104407.2, 106495),
  ('L0038', 137643.46, 140396),
  ('L0040', 113979.6, 116259),
  ('L0042', 94854, 96751),
  ('L0020', 905.84208, 923.96),
  ('L0021', 905.84208, 923.96),
  ('L0022', 905.84208, 923.96),
  ('L0023', 1334.929232, 1361.63),
  ('L0037', 151825.2, 154862),
  ('S00008', 22044.35, 22706),
  ('R0036', 1260, 1309),
  ('P0043', 13233.4525, 13763),
  ('P0001', 8858, 9375),
  ('P0041GRIS', 80788.581, 86444),
  ('P0041TRANS', 80788.581, 86444),
  ('G0008', 5400, 6000);

do $$
begin
  -- Que estén todos en la lista vigente con el precio de antes: si alguien los
  -- cambió mientras tanto, no se pisa.
  if (select count(*)
        from public.consumibles_lista_items i
        join _nuevos n on n.codigo = i.codigo and abs(i.precio - n.precio_antes) < 0.000001
       where i.lista_id = '6640acbd-3a3d-4492-8b06-74dea0d62951') <> 46 then
    raise exception 'Los renglones no están como se esperaba (precio de antes distinto o faltan): revisar a mano';
  end if;
end $$;

update public.consumibles_lista_items i
   set precio = n.precio,
       costo_ars = round(n.precio * case when i.moneda = 'USD' then l.dolar_vendedor else 1 end, 4)
  from _nuevos n, public.consumibles_listas l
 where i.lista_id = '6640acbd-3a3d-4492-8b06-74dea0d62951'
   and l.id = i.lista_id
   and i.codigo = n.codigo;

update public.consumibles_config c
   set costo_unitario_ars = round(i.costo_ars / c.factor_precio_lista, 4)
  from public.consumibles_lista_items i
  join _nuevos n on n.codigo = i.codigo
 where i.lista_id = '6640acbd-3a3d-4492-8b06-74dea0d62951'
   and c.costo_lista_item_id = i.id
   and not c.precio_revision_pendiente
   and c.factor_precio_lista > 0;

do $$
begin
  if (select count(*)
        from public.consumibles_config c
        join public.consumibles_lista_items i on i.id = c.costo_lista_item_id
        join _nuevos n on n.codigo = i.codigo and i.precio = n.precio
       where c.costo_unitario_ars = round(i.costo_ars / c.factor_precio_lista, 4)) <> 46 then
    raise exception 'No quedaron los 46 costos por unidad actualizados';
  end if;
end $$;

commit;
