# Esquema vivo

Copia de lo que corre en producción: una función por archivo en `funciones/` y todos los triggers en `triggers.sql`. No se aplica: es la referencia.

Para redefinir una función, partí de acá y no de la última migración, porque varias se cambiaron a mano en la base. Las diferencias ya revisadas están en `tools/drift-base/conocidos.json`.

Para actualizarla: `bash tools/drift-base/bajar.sh <carpeta>`, después `node tools/drift-base/esquema.mjs <carpeta>` y `node tools/drift-base/comparar.mjs <carpeta>`.
