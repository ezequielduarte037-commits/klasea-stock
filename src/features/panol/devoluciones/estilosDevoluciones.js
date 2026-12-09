// Devoluciones del pañol, encima del mostrador (CSS_MOSTRADOR + CSS_PANOL).
// Dos colores con significado y nada más:
//   teal  — vuelve sano al stock (el mismo de "devolución" en consumibles)
//   rojo  — fallado: queda apartado y se reclama
// Todo bajo `.mst.dvl`; sólo tokens del tema, nada de ámbar.

const MONO = "'JetBrains Mono', 'IBM Plex Mono', monospace";

export const CSS_DEVOLUCIONES = `
.dvl-portal { position: fixed; top: 0; right: 0; bottom: 0; left: 0; z-index: 95; }
.dvl-raiz { position: relative; flex: 1; min-height: 0; }

/* ── Los dos caminos ── */
.mst.dvl .dvl-caminos { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }
.mst.dvl .dvl-camino {
  display: grid; grid-template-columns: auto minmax(0, 1fr); gap: 4px 12px; align-items: start; text-align: left;
  min-height: 92px; padding: 14px; border: 1px solid var(--border-2); border-radius: 16px;
  background: var(--panel-solid); color: var(--text); transition: border-color .15s, background-color .15s, transform .12s;
}
.mst.dvl .dvl-camino:active { transform: scale(.985); }
.mst.dvl .dvl-camino-icono { grid-row: span 2; width: 38px; height: 38px; border-radius: 12px; display: grid; place-items: center; background: var(--panel-2); color: var(--muted); }
.mst.dvl .dvl-camino strong { font-size: 15px; font-weight: 650; line-height: 1.25; }
.mst.dvl .dvl-camino span { font-size: 12.5px; line-height: 1.4; color: var(--dim); }
.mst.dvl .dvl-camino.is-sano:hover { border-color: var(--teal-border); }
.mst.dvl .dvl-camino.is-falla:hover { border-color: var(--red-border); }
.mst.dvl .dvl-camino.is-sano.is-elegido { border-color: var(--teal); background: var(--teal-soft); }
.mst.dvl .dvl-camino.is-sano.is-elegido .dvl-camino-icono { background: var(--teal); color: var(--inverse-text); }
.mst.dvl .dvl-camino.is-falla.is-elegido { border-color: var(--red); background: var(--red-soft); }
.mst.dvl .dvl-camino.is-falla.is-elegido .dvl-camino-icono { background: var(--red); color: var(--inverse-text); }
.mst.dvl .dvl-camino.is-elegido span { color: var(--muted); }

.mst.dvl .dvl-fila-cant { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
.mst.dvl .dvl-fila-cant .mst-cant-valor { width: 76px; text-align: center; outline: none; }
.mst.dvl .dvl-de { font-size: 13px; color: var(--dim); }
.mst.dvl .dvl-de .mst-num { color: var(--text); font-weight: 600; }
.mst.dvl .dvl-nota { font-size: 12.5px; line-height: 1.45; color: var(--dim); }
.mst.dvl .dvl-nota.is-teal { color: var(--teal); }
.mst.dvl .dvl-nota.is-rojo { color: var(--red); }
.mst.dvl .mst-opcion.is-elegida.is-teal { border-color: var(--teal); background: var(--teal-soft); color: var(--teal); }
.mst.dvl .mst-opcion.is-elegida.is-rojo { border-color: var(--red); background: var(--red-soft); color: var(--red); }
.mst.dvl .mst-btn-grande.is-falla { background: var(--red); }
.mst.dvl .dvl-campo { width: 100%; min-height: 44px; font-size: 14px; }

/* ── Panel ── */
.mst.dvl .mst-cuerpo { grid-template-columns: minmax(0, 1fr) minmax(360px, 440px); }
.mst.dvl .dvl-res { width: 100%; cursor: pointer; }
.mst.dvl .dvl-res:hover { background: var(--teal-soft); }
.mst.dvl .dvl-res .mst-res-nombre { white-space: normal; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.mst.dvl .dvl-res-cant { font-family: ${MONO}; font-size: 14px; font-weight: 700; color: var(--text); white-space: nowrap; }
.mst.dvl .dvl-res-cant small { font-family: 'Outfit', system-ui, sans-serif; font-size: 11.5px; font-weight: 500; color: var(--dim); }
.mst.dvl .dvl-res-ir {
  display: inline-flex; align-items: center; gap: 5px; min-height: 32px; padding: 0 11px; border-radius: 9px;
  border: 1px solid var(--teal-border); background: var(--teal-soft); color: var(--teal); font-size: 12.5px; font-weight: 600; white-space: nowrap;
}
.mst.dvl .dvl-mas { justify-self: center; border: 0; background: transparent; color: var(--blue); font-size: 13px; font-weight: 600; padding: 6px 10px; }

/* Seguimiento (columna derecha) */
.mst.dvl .dvl-tabs { display: flex; gap: 2px; padding: 3px; margin: 12px 14px 0; border: 1px solid var(--border-2); border-radius: 12px; background: var(--panel-solid); flex-shrink: 0; }
.mst.dvl .dvl-tab {
  flex: 1; display: inline-flex; align-items: center; justify-content: center; gap: 7px; min-height: 36px; padding: 0 10px;
  border: 0; border-radius: 9px; background: transparent; color: var(--dim); font-size: 13px; font-weight: 500; white-space: nowrap;
}
.mst.dvl .dvl-tab .mst-num { font-size: 12px; }
.mst.dvl .dvl-tab.is-activo { background: var(--blue-soft); color: var(--blue); font-weight: 600; }
.mst.dvl .dvl-tab.is-activo.is-teal { background: var(--teal-soft); color: var(--teal); }
.mst.dvl .dvl-reclamo { margin: 10px 14px 0; font-size: 12.5px; color: var(--dim); }
.mst.dvl .dvl-reclamo .mst-num { color: var(--cyan); font-weight: 700; }
.mst.dvl .dvl-seg { flex: 1; min-height: 0; overflow: auto; padding: 4px 0 16px; }
.mst.dvl .dvl-grupo { padding: 12px 14px 0; display: grid; gap: 7px; }
.mst.dvl .dvl-grupo-titulo { display: flex; align-items: center; gap: 8px; font-size: 11px; font-weight: 600; letter-spacing: .07em; text-transform: uppercase; color: var(--dim); }
.mst.dvl .dvl-grupo-titulo i { width: 7px; height: 7px; border-radius: 50%; background: currentColor; }
.mst.dvl .dvl-grupo-titulo .mst-num { margin-left: auto; letter-spacing: 0; }
.mst.dvl .dvl-grupo.is-decidir .dvl-grupo-titulo i { color: var(--red); }
.mst.dvl .dvl-grupo.is-reparacion .dvl-grupo-titulo i { color: var(--violet); }
.mst.dvl .dvl-grupo.is-reposicion .dvl-grupo-titulo i { color: var(--cyan); }
.mst.dvl .dvl-grupo.is-stock .dvl-grupo-titulo i { color: var(--teal); }
.mst.dvl .dvl-grupo-vacio { font-size: 12.5px; color: var(--dim); padding: 2px 0 4px; }

.mst.dvl .dvl-item {
  display: grid; gap: 4px; width: 100%; padding: 10px 12px; text-align: left;
  border: 1px solid var(--border); border-radius: 12px; background: var(--panel-solid); color: var(--text);
  transition: border-color .15s;
}
.mst.dvl .dvl-item:hover { border-color: var(--blue-border); }
.mst.dvl .dvl-item.is-viejo { border-color: var(--red-border); }
.mst.dvl .dvl-item-fila { display: flex; align-items: baseline; gap: 8px; min-width: 0; }
.mst.dvl .dvl-item-nombre { flex: 1; min-width: 0; font-size: 13.5px; font-weight: 600; line-height: 1.3; }
.mst.dvl .dvl-item-cant { font-family: ${MONO}; font-size: 12.5px; font-weight: 700; flex-shrink: 0; }
.mst.dvl .dvl-item-sub { display: flex; flex-wrap: wrap; gap: 2px 8px; font-size: 12px; color: var(--dim); }
.mst.dvl .dvl-item-sub .is-rojo { color: var(--red); font-weight: 600; }
.mst.dvl .dvl-item-nota { font-size: 12px; color: var(--muted); line-height: 1.4; overflow: hidden; text-overflow: ellipsis; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; }
.mst.dvl .dvl-pista {
  display: inline-flex; align-items: center; gap: 5px; width: fit-content; padding: 2px 8px; border-radius: 7px;
  border: 1px solid var(--teal-border); background: var(--teal-soft); color: var(--teal); font-size: 11.5px; font-weight: 600;
}

/* Etiquetas chicas dentro de la ficha */
.mst.dvl .dvl-chips { display: flex; flex-wrap: wrap; gap: 6px; }
.mst.dvl .dvl-chip { display: inline-flex; align-items: center; gap: 5px; padding: 3px 9px; border-radius: 8px; border: 1px solid var(--border-2); font-size: 12px; font-weight: 600; color: var(--muted); background: var(--panel); }
.mst.dvl .dvl-chip.is-cian { color: var(--cyan); border-color: var(--cyan-border); background: var(--cyan-soft); }
.mst.dvl .dvl-chip.is-rojo { color: var(--red); border-color: var(--red-border); background: var(--red-soft); }
.mst.dvl .dvl-chip.is-violeta { color: var(--violet); border-color: var(--violet-border); background: var(--violet-soft); }
.mst.dvl .dvl-chip.is-verde { color: var(--green); border-color: var(--green-border); background: var(--green-soft); }
.mst.dvl .dvl-chip.is-teal { color: var(--teal); border-color: var(--teal-border); background: var(--teal-soft); }
.mst.dvl .dvl-datos { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 8px; }
.mst.dvl .dvl-dato { padding: 8px 10px; border: 1px solid var(--border); border-radius: 10px; background: var(--panel); min-width: 0; }
.mst.dvl .dvl-dato span { display: block; font-size: 10.5px; font-weight: 600; letter-spacing: .07em; text-transform: uppercase; color: var(--dim); }
.mst.dvl .dvl-dato b { display: block; margin-top: 2px; font-size: 13px; font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.mst.dvl .dvl-cita { padding: 9px 12px; border-radius: 10px; border: 1px solid var(--border); background: var(--panel); font-size: 13px; line-height: 1.45; }
.mst.dvl .dvl-acciones { display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 8px; }
.mst.dvl .dvl-accion {
  min-height: 46px; padding: 0 12px; border: 1px solid var(--border-2); border-radius: 12px; background: var(--panel-solid);
  color: var(--text); font-size: 13.5px; font-weight: 600; display: inline-flex; align-items: center; justify-content: center; gap: 7px; text-align: center;
}
.mst.dvl .dvl-accion:hover:not(:disabled) { border-color: var(--blue); }
.mst.dvl .dvl-accion:disabled { opacity: .5; cursor: not-allowed; }
.mst.dvl .dvl-accion.is-teal { border-color: var(--teal-border); background: var(--teal-soft); color: var(--teal); }
.mst.dvl .dvl-accion.is-teal:hover:not(:disabled) { border-color: var(--teal); }
.mst.dvl .dvl-accion.is-apagada { color: var(--muted); font-weight: 500; }
.mst.dvl .dvl-hito { display: flex; align-items: baseline; gap: 8px; font-size: 12.5px; }
.mst.dvl .dvl-hito i { width: 6px; height: 6px; border-radius: 50%; background: var(--blue); flex-shrink: 0; transform: translateY(-1px); }
.mst.dvl .dvl-hito .mst-num { font-size: 11.5px; color: var(--dim); }
.mst.dvl .dvl-hito span { color: var(--dim); }
.mst.dvl .dvl-notas { display: grid; gap: 6px; }
.mst.dvl .dvl-nota-item { padding: 8px 10px; border: 1px solid var(--border); border-radius: 10px; background: var(--panel); font-size: 13px; line-height: 1.45; }
.mst.dvl .dvl-nota-item small { display: block; margin-top: 3px; font-size: 11.5px; color: var(--dim); }
.mst.dvl .dvl-anotar { display: flex; gap: 8px; }
.mst.dvl .dvl-anotar .ui-input { flex: 1; min-width: 0; min-height: 42px; }

/* Una columna: el seguimiento va abajo del buscador, no arriba. */
.mst.dvl.is-angosto .mst-col-carrito { order: 0; border-top: 1px solid var(--border); border-bottom: 0; }
.mst.dvl.is-angosto .dvl-seg { overflow: visible; }
@media (max-width: 640px) {
  .mst.dvl .dvl-caminos { grid-template-columns: minmax(0, 1fr); }
  .mst.dvl .dvl-camino { min-height: 0; }
}
`;
