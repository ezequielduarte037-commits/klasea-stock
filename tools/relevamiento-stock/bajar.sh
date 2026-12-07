#!/bin/bash
# Baja una copia de solo lectura de lo que usa el relevamiento (07/12/2026).
# Uso: bash tools/relevamiento-stock/bajar.sh <carpeta>   y después
#      node tools/relevamiento-stock/relevamiento.mjs <carpeta>   (deja hallazgos.json)
#      node tools/relevamiento-stock/impacto.mjs <carpeta>
D="${1:?carpeta de salida}"; mkdir -p "$D"
dump(){ npx supabase db query --linked --read-only -o json "$2" < /dev/null 2>/dev/null | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const i=s.indexOf("{");if(i<0){console.error("FALLO "+process.argv[1]);process.exit(1)}const j=JSON.parse(s.slice(i));require("fs").writeFileSync(process.argv[1],JSON.stringify(j.rows));console.log(process.argv[1], j.rows.length)})' "$D/$1.json"; }
dump snap "select * from panol_obra_materiales_snapshot"
dump audit "select id, snapshot_id, obra_id, material_id, campo, valor_anterior, valor_nuevo, origen, nota, actor_id, created_at from panol_obra_materiales_snapshot_audit"
dump envio_items "select id, envio_id, purchase_request_item_id, descripcion, cantidad, cantidad_recibida, estado, obra_snapshot_item_id, material_id, marcado_at, created_at from panol_envio_items"
dump envios "select id, origen, titulo, obra_id, sede, estado, recibido_at, created_at from panol_envios"
dump obras "select id, codigo, estado, linea, linea_nombre, fecha_fin_real, solo_stock from produccion_obras"
dump modelo "select material_id, modelo, cantidad, variante from panol_material_modelo"
dump mats "select id, codigo, descripcion, es_consumible, precio_unitario, moneda, activo, unidad_medida from panol_materiales"
dump users "select id, email from auth.users"
