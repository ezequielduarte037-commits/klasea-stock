#!/bin/bash
# Baja (sólo lectura) las funciones, triggers, columnas, índices y políticas que hay en producción.
# Uso: bash tools/drift-base/bajar.sh <carpeta>
#      node tools/drift-base/esquema.mjs <carpeta>      → reescribe supabase/esquema-vivo/
#      node tools/drift-base/comparar.mjs <carpeta>     → diferencias base / migraciones / app
D="${1:?carpeta de salida}"; mkdir -p "$D"
dump(){ npx supabase db query --linked --read-only -o json "$2" < /dev/null 2>/dev/null | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const i=s.indexOf("{");if(i<0){console.error("FALLO "+process.argv[1]);process.exit(1)}const j=JSON.parse(s.slice(i));require("fs").writeFileSync(process.argv[1],JSON.stringify(j.rows));console.log(process.argv[1], j.rows.length)})' "$D/$1.json"; }
dump funcs "select p.proname as nombre, pg_get_function_identity_arguments(p.oid) as args, p.prosecdef as definer, pg_get_functiondef(p.oid) as def from pg_proc p join pg_namespace n on n.oid=p.pronamespace left join pg_depend d on d.objid=p.oid and d.deptype='e' where n.nspname='public' and d.objid is null and p.prokind in ('f','p') order by 1,2"
dump trigs "select c.relname as tabla, t.tgname as nombre, t.tgenabled as habilitado, pg_get_triggerdef(t.oid) as def from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and not t.tgisinternal order by 1,2"
dump cols "select table_name t, column_name c from information_schema.columns where table_schema='public'"
dump idx "select indexname i from pg_indexes where schemaname='public'"
dump pol "select tablename t, policyname p from pg_policies where schemaname in ('public','storage')"
dump cron "select jobname, schedule, active from cron.job order by 1"
