-- Retiros cuya cantidad cambió la sincronización de la matriz cuando el renglón
-- ya estaba en el estante o retirado (ver 20261207170000_matriz_no_pisa_stock).
-- Se vuelve a lo que llegó / salió de verdad. No mueve el stock: son renglones egresados.
select set_config('app.audit_origin', 'regularizacion_retiros_matriz_20261207', true);
select set_config('app.audit_note', 'Corrección 07/12/2026: cantidad retirada alterada por la matriz; se vuelve a la real.', true);

-- Llave corte Blue Sea 52-26: llegaron 7 (aviso 21/07); la matriz la pasó a 8 el 03/08 y salió "8" el 07/09.
update panol_obra_materiales_snapshot set cantidad = 7, cantidad_egresada = 7
 where id = '99916cf0-a84b-43ad-be8f-06db8117dddc' and cantidad = 8 and cantidad_egresada = 8;
-- Cierre americano 55-2: pedidos y llegados 2 (29/10); la matriz lo pasó a 4 el 03/11 y salió "4" el 06/11.
update panol_obra_materiales_snapshot set cantidad = 2, cantidad_egresada = 2
 where id = '0f93e0f6-1425-4452-a007-97cbad45f0e7' and cantidad = 4 and cantidad_egresada = 4;
-- Conector Whale WX1531 52-27: llegaron 5, salió 1 a 37-45 el 08/10 (quedaron 4); la matriz lo pasó a 5 el 03/11 y salió "5" el 26/11.
update panol_obra_materiales_snapshot set cantidad = 4, cantidad_egresada = 5
 where id = 'b181d741-fd40-42bd-b29e-2a0453a665b9' and cantidad = 5 and cantidad_egresada = 6;
-- Bomba aire acondicionado 55-2: regularizada como entregada con 4 el 12/08; la matriz la bajó a 3 el 19/10.
update panol_obra_materiales_snapshot set cantidad = 4
 where id = '7fd31fa4-6898-4512-a046-0570dee0c1ed' and cantidad = 3 and estado = 'egresado';
