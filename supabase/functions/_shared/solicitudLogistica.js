export const PLANTILLAS = [
  {
    codigo: "desmolde",
    nombre: "Desmolde",
    detalle: "2 grúas + 1 camión · Pampa a Chubut",
    modalidad: "traslado",
    carga: "Desmolde de casco / cubierta",
    transportes: [{ tipo: "grua", cantidad: 2, proveedor: "" }, { tipo: "camion", cantidad: 1, proveedor: "" }],
    paradas: [
      { tipo: "origen", lugar: "Galpón Pampa", direccion: "", recibe: "", telefono: "" },
      { tipo: "destino", lugar: "Galpón Chubut", direccion: "", recibe: "", telefono: "" },
    ],
  },
  {
    codigo: "traslado_techo",
    nombre: "Traslado de techo",
    detalle: "1 hidrogrúa realiza todo el traslado",
    modalidad: "traslado",
    carga: "Traslado de techo",
    transportes: [{ tipo: "hidrogrua", cantidad: 1, proveedor: "" }],
    paradas: [
      { tipo: "origen", lugar: "Galpón Pampa", direccion: "", recibe: "", telefono: "" },
      { tipo: "destino", lugar: "Galpón Chubut", direccion: "", recibe: "", telefono: "" },
    ],
  },
  {
    codigo: "trabajo_en_sitio",
    nombre: "Trabajo en un galpón",
    detalle: "Grúa o hidrogrúa sin traslado",
    modalidad: "trabajo_en_sitio",
    carga: "Trabajo de izaje",
    transportes: [{ tipo: "grua", cantidad: 1, proveedor: "" }],
    paradas: [{ tipo: "lugar", lugar: "", direccion: "", recibe: "", telefono: "" }],
  },
];

export function timeValue(value) {
  return value ? String(value).slice(0, 5) : null;
}

export function transportPayload(form) {
  const rows = (form.transportes || [])
    .filter((row) => row?.tipo && Number(row.cantidad) > 0)
    .map((row) => ({
      tipo: row.tipo,
      cantidad: Math.max(1, Number(row.cantidad) || 1),
      proveedor: String(row.proveedor || "").trim() || null,
    }));
  return rows.length ? rows : [{ tipo: form.tipoTransporte || "otro", cantidad: 1, proveedor: null }];
}

export function solicitudPayload(form, profile) {
  const fecha = form.fechaSolicitada;
  const transportes = transportPayload(form);
  return {
    clase: "solicitud_logistica",
    estado: "solicitado",
    tipo: "traslado",
    tipo_transporte: transportes[0].tipo,
    transportes,
    modalidad: form.modalidad || "traslado",
    plantilla_codigo: form.plantillaCodigo || null,
    proveedor_logistico: null,
    titulo: form.carga.trim(),
    carga: form.carga.trim(),
    obra: form.obra.trim() || null,
    fecha,
    hora: timeValue(form.horaSolicitada),
    fecha_solicitada: fecha,
    hora_solicitada: timeValue(form.horaSolicitada),
    paradas: form.paradas,
    prioridad: form.urgente ? "urgente" : "normal",
    urgente_motivo: form.urgenteMotivo.trim() || null,
    notas: form.observaciones.trim() || null,
    viaje_sugerido_id: form.viajeSugeridoId || null,
    union_estado: form.viajeGrupoId ? "aceptada" : form.viajeSugeridoId ? "sugerida" : "sin_evaluar",
    created_by: profile.id,
    updated_by: profile.id,
  };
}

export function respuestaFechaPayload(row, aceptar, actorId) {
  return aceptar ? {
    estado: "fecha_aceptada",
    fecha: row.fecha_propuesta,
    hora: timeValue(row.hora_propuesta),
    aceptado_por: actorId,
    aceptado_at: new Date().toISOString(),
    updated_by: actorId,
  } : {
    estado: "solicitado",
    fecha: row.fecha_solicitada,
    hora: timeValue(row.hora_solicitada),
    fecha_propuesta: null,
    hora_propuesta: null,
    propuesta_mensaje: "La fecha propuesta fue rechazada por el solicitante.",
    aceptado_por: null,
    aceptado_at: null,
    updated_by: actorId,
  };
}
