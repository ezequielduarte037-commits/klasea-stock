import { supabase } from "@/supabaseClient";
import { lineaDe, proveedoresDeProducto } from "./pizarra";

// Tablas de 20261203120000_compras_pizarra.sql.

export async function cargarPizarra() {
  const [obras, columnas, semanas, estados, proveedores, categorias] = await Promise.all([
    supabase.from("produccion_obras")
      .select("id,codigo,linea_nombre,linea_id,estado,desmolde_estimado,desmolde_real,atraso_dias,solo_stock")
      .neq("estado", "terminada")
      .order("codigo"),
    supabase.from("compras_pizarra_columnas").select("*").eq("activo", true).order("orden").order("nombre"),
    supabase.from("compras_pizarra_semanas").select("columna_id,linea,semana"),
    supabase.from("compras_pizarra_estados").select("*"),
    supabase.from("panol_proveedores").select("nombre").eq("activo", true).order("nombre"),
    supabase.from("panol_categorias").select("nombre").order("nombre"),
  ]);
  for (const r of [obras, columnas, semanas, estados]) if (r.error) throw r.error;

  return {
    obras: (obras.data ?? [])
      .filter((o) => o.solo_stock !== true)
      .map((o) => {
        const desmolde = o.desmolde_real || o.desmolde_estimado || null;
        return {
          id: o.id,
          codigo: o.codigo || "—",
          linea: lineaDe(o.linea_nombre, o.codigo),
          desmolde,
          desmoldeReal: !!o.desmolde_real,
        };
      }),
    columnas: columnas.data ?? [],
    semanas: new Map((semanas.data ?? []).map((s) => [`${s.columna_id}|${s.linea}`, Number(s.semana)])),
    estados: new Map((estados.data ?? []).map((e) => [`${e.obra_id}|${e.columna_id}`, e])),
    sugerencias: {
      proveedores: (proveedores.data ?? []).map((p) => p.nombre).filter(Boolean),
      rubros: (categorias.data ?? []).map((c) => c.nombre).filter(Boolean),
    },
  };
}

async function traerPaginado(armar) {
  const filas = [];
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await armar().range(desde, desde + 999);
    if (error) throw error;
    filas.push(...(data ?? []));
    if (!data || data.length < 1000) break;
  }
  return filas;
}

/**
 * Principal y alternativos de cada producto (material_id → { principal,
 * alternativos }), con la misma regla que la lista del barco. Sirve para que
 * la columna de un proveedor avise lo que ese proveedor también vende.
 */
export async function cargarProveedoresProductos() {
  const [provs, vinculos, precios, elegidos] = await Promise.all([
    traerPaginado(() => supabase.from("panol_proveedores").select("id,nombre").order("id")),
    traerPaginado(() => supabase.from("panol_material_proveedores").select("material_id,proveedor_id").order("material_id").order("proveedor_id")),
    traerPaginado(() => supabase.from("panol_precios").select("id,material_id,proveedor_id,proveedor,fecha,created_at").gt("precio_unitario", 0).order("id")),
    // La columna llega con 20261203160000_panol_proveedor_elegido: sin ella, no hay elecciones.
    traerPaginado(() => supabase.from("panol_materiales").select("id,proveedor,proveedor_elegido_at").not("proveedor_elegido_at", "is", null).order("id"))
      .catch(() => []),
  ]);
  const nombre = new Map(provs.map((p) => [p.id, p.nombre]));
  const datos = new Map();
  const de = (id) => {
    if (!datos.has(id)) datos.set(id, { ficha: "", elegidoAt: null, precios: [], vinculos: [] });
    return datos.get(id);
  };
  for (const v of vinculos) {
    const n = nombre.get(v.proveedor_id);
    if (n) de(v.material_id).vinculos.push(n);
  }
  for (const p of precios) {
    const n = String(p.proveedor || nombre.get(p.proveedor_id) || "").trim();
    if (n) de(p.material_id).precios.push({ nombre: n, fecha: p.fecha || String(p.created_at || "").slice(0, 10) });
  }
  for (const m of elegidos) Object.assign(de(m.id), { ficha: m.proveedor || "", elegidoAt: m.proveedor_elegido_at });
  const out = new Map();
  for (const [id, d] of datos) out.set(id, proveedoresDeProducto(d));
  return out;
}

export async function guardarEstado(obraId, columnaId, cambios) {
  if (!cambios) {
    const { error } = await supabase.from("compras_pizarra_estados").delete().eq("obra_id", obraId).eq("columna_id", columnaId);
    if (error) throw error;
    return null;
  }
  const fila = { obra_id: obraId, columna_id: columnaId, ...cambios };
  const { data, error } = await supabase.from("compras_pizarra_estados")
    .upsert(fila, { onConflict: "obra_id,columna_id" })
    .select()
    .single();
  if (error) throw error;
  return data;
}

export async function guardarEstados(filas) {
  if (!filas.length) return [];
  const { data, error } = await supabase.from("compras_pizarra_estados")
    .upsert(filas, { onConflict: "obra_id,columna_id" })
    .select();
  if (error) throw error;
  return data ?? [];
}

export async function guardarSemana(columnaId, linea, semana) {
  const q = semana == null
    ? supabase.from("compras_pizarra_semanas").delete().eq("columna_id", columnaId).eq("linea", linea)
    : supabase.from("compras_pizarra_semanas").upsert({ columna_id: columnaId, linea, semana }, { onConflict: "columna_id,linea" });
  const { error } = await q;
  if (error) throw error;
}

export async function crearColumna({ nombre, corto, tipo, lineas, semana, orden }) {
  const { data, error } = await supabase.from("compras_pizarra_columnas")
    .insert({ nombre: nombre.trim(), corto: (corto || "").trim() || null, tipo, lineas: lineas?.length ? lineas : null, orden })
    .select()
    .single();
  if (error) throw error;
  if (semana != null) await guardarSemana(data.id, "*", semana);
  return data;
}

export async function actualizarColumna(id, cambios) {
  const { error } = await supabase.from("compras_pizarra_columnas").update(cambios).eq("id", id);
  if (error) throw error;
}

/** Reordenar: se guarda el orden de todas para que quede prolijo (1, 2, 3…). */
export async function guardarOrden(ids) {
  await Promise.all(ids.map((id, i) => actualizarColumna(id, { orden: i + 1 })));
}
