// Pizarra de Compras. Todo bajo .pz (la pantalla) o .pz-pop (los globos, que
// van en un portal con .cmp-ambito para heredar los tonos de Compras).
export const CSS_PIZARRA = `
.pz { display: grid; gap: 14px; min-width: 0; }
.pz .pz-t[data-tono] { color: var(--t); }

/* ── Agenda ── */
.pz .pz-agenda { display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 10px; }
.pz .pz-carril {
  display: flex; flex-direction: column; min-width: 0; max-height: 320px;
  border: 1px solid var(--border); border-top: 2px solid var(--t, var(--border-2)); border-radius: 3px;
  background: var(--panel-solid);
  animation: pz-entra .4s cubic-bezier(.22,1,.36,1) both;
}
.pz .pz-carril:nth-child(2) { animation-delay: 40ms; }
.pz .pz-carril:nth-child(3) { animation-delay: 80ms; }
.pz .pz-carril:nth-child(4) { animation-delay: 120ms; }
.pz .pz-carril:nth-child(5) { animation-delay: 160ms; }
.pz .pz-carril-cab { display: flex; align-items: baseline; justify-content: space-between; gap: 8px; padding: 10px 12px 8px; border-bottom: 1px solid var(--border); }
.pz .pz-carril-cab span { font-size: 10.5px; font-weight: 500; letter-spacing: .18em; text-transform: uppercase; color: var(--t, var(--dim)); white-space: nowrap; }
.pz .pz-carril[data-tono="neutro"] .pz-carril-cab span { color: var(--dim); }
.pz .pz-carril-cab b { font-size: 26px; font-weight: 300; line-height: 1; color: var(--text); }
.pz .pz-carril-cuerpo { flex: 1; min-height: 0; overflow-y: auto; padding: 4px 12px 10px; scrollbar-width: thin; }
.pz .pz-carril-nada { padding: 10px 0 4px; font-size: 12px; color: var(--subtle); }
.pz .pz-ag-grupo { padding: 8px 0 6px; border-bottom: 1px solid var(--border); }
.pz .pz-ag-grupo:last-child { border-bottom: 0; }
.pz .pz-ag-nom { display: flex; align-items: center; gap: 6px; font-size: 12.5px; font-weight: 600; margin-bottom: 5px; min-width: 0; }
.pz .pz-ag-nom svg { color: var(--dim); flex-shrink: 0; }
.pz .pz-ag-nom span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.pz .pz-ag-barcos { display: flex; flex-wrap: wrap; gap: 4px; }
.pz .pz-ag-barco {
  display: inline-flex; align-items: baseline; gap: 6px; min-height: 26px; padding: 3px 8px;
  border: 1px solid var(--t-borde, var(--border)); border-radius: 3px; background: var(--t-soft, var(--panel-2));
  color: var(--text); font: inherit; font-size: 11.5px; cursor: pointer;
  transition: border-color .15s, transform .15s;
}
.pz .pz-ag-barco:hover { border-color: var(--t, var(--border-2)); transform: translateY(-1px); }
.pz .pz-ag-barco b { font-weight: 600; }
.pz .pz-ag-barco span { color: var(--t, var(--dim)); font-size: 11px; }
.pz .pz-ag-barco[data-tono="neutro"] span { color: var(--dim); }

/* ── Filtros y leyenda ── */
.pz .pz-filtros { gap: 8px 10px; }
.pz .pz-check { display: inline-flex; align-items: center; gap: 7px; min-height: 36px; padding: 0 12px; border: 1px solid var(--border); border-radius: 11px; background: var(--panel); font-size: 12.5px; color: var(--dim); cursor: pointer; white-space: nowrap; }
.pz .pz-check input { accent-color: var(--blue); }
.pz .pz-check .mono { color: var(--subtle); font-size: 11px; }
.pz .pz-items-estado { display: inline-flex; align-items: center; gap: 6px; font-size: 11.5px; color: var(--subtle); }
.pz .pz-leyenda { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 16px; font-size: 11.5px; color: var(--dim); }
.pz .pz-leyenda > span { display: inline-flex; align-items: center; gap: 6px; }
.pz .pz-ley { display: inline-block; width: 16px; height: 11px; border-radius: 2px; border: 1px solid var(--t-borde, var(--border)); background: transparent; }
.pz .pz-ley[data-clave="vencido"] { background: var(--t-soft); }
.pz .pz-ley[data-clave="ya"] { background: var(--t-soft); }
.pz .pz-ley[data-clave="proximo"] { border-color: var(--t-borde); }
.pz .pz-ley[data-clave="confirmar"] { border-style: dashed; }
.pz .pz-ley.lleno { background: var(--t-soft); border-left: 3px solid var(--t); }
.pz .pz-ley-sep { width: 1px; height: 14px; background: var(--border); }
.pz .pz-vacio { padding: 34px 12px; text-align: center; font-size: 13px; color: var(--dim); border: 1px dashed var(--border); border-radius: 3px; }

/* ── Tabla por línea ── */
.pz .pz-linea { display: grid; gap: 0; min-width: 0; animation: pz-entra .45s cubic-bezier(.22,1,.36,1) both; }
.pz .pz-banda {
  display: flex; align-items: baseline; gap: 4px 22px; flex-wrap: wrap;
  padding: 12px 18px 12px; border: 1px solid var(--border-2); border-radius: 3px 3px 0 0;
  background: var(--panel-solid-3); color: var(--text);
  --pz-filete: var(--border-2);
}
:root[data-theme="light"] .pz .pz-banda, :root[data-theme="hc"] .pz .pz-banda { background: var(--text); color: var(--bg); border-color: transparent; --pz-filete: color-mix(in srgb, var(--bg) 24%, transparent); }
.pz .pz-banda-nom { font-size: 24px; font-weight: 300; letter-spacing: .1em; text-transform: uppercase; line-height: 1; }
.pz .pz-banda-dato { font-size: 10.5px; font-weight: 500; letter-spacing: .2em; text-transform: uppercase; opacity: .7; padding-left: 18px; border-left: 1px solid var(--pz-filete); }
.pz .pz-scroll { overflow-x: auto; border: 1px solid var(--border); border-top: 0; border-radius: 0 0 3px 3px; background: var(--panel-solid); scrollbar-width: thin; }
.pz .pz-tabla { border-collapse: separate; border-spacing: 0; width: 100%; min-width: max-content; }
.pz .pz-tabla thead th {
  padding: 9px 4px 8px; border-bottom: 1px solid var(--border-2); background: var(--panel-solid);
  font-weight: 400; text-align: center; vertical-align: bottom;
}
.pz .pz-th { display: grid; gap: 2px; justify-items: center; }
.pz .pz-th-nom { display: inline-flex; align-items: center; gap: 4px; font-size: 10.5px; font-weight: 500; letter-spacing: .1em; text-transform: uppercase; color: var(--text); white-space: nowrap; }
.pz .pz-th-nom svg { color: var(--subtle); }
.pz .pz-th-sem { font-size: 10px; color: var(--subtle); }
.pz .pz-tabla th.pz-th-barco, .pz .pz-barco {
  position: sticky; left: 0; z-index: 2; background: var(--panel-solid); text-align: left;
  border-right: 1px solid var(--border); min-width: 132px;
}
.pz .pz-tabla th.pz-th-barco { padding-left: 14px; font-size: 10.5px; font-weight: 500; letter-spacing: .18em; text-transform: uppercase; color: var(--dim); z-index: 3; }
.pz .pz-barco { padding: 0; border-bottom: 1px solid var(--border); font-weight: 400; }
.pz .pz-barco button {
  display: grid; gap: 1px; width: 100%; min-height: 54px; padding: 6px 12px 6px 14px; border: 0; background: transparent;
  color: var(--text); font: inherit; text-align: left; cursor: pointer;
}
.pz .pz-barco button:hover { background: var(--panel-2); }
.pz .pz-barco b { font-size: 15px; font-weight: 500; }
.pz .pz-barco small { font-size: 11px; color: var(--dim); white-space: nowrap; }
.pz .pz-td { padding: 3px; border-bottom: 1px solid var(--border); border-left: 1px solid color-mix(in srgb, var(--border) 55%, transparent); }
.pz .pz-tabla tbody tr:last-child .pz-td, .pz .pz-tabla tbody tr:last-child .pz-barco { border-bottom: 0; }
.pz .pz-na { display: block; width: 100%; min-width: 98px; height: 48px; border-radius: 2px; background: repeating-linear-gradient(135deg, transparent 0 5px, var(--panel-2) 5px 6px); }

/* Casillero */
.pz .pz-cas {
  position: relative; display: grid; align-content: center; gap: 1px; width: 100%; min-width: 98px; height: 48px; padding: 4px 16px;
  border: 1px solid transparent; border-radius: 2px; background: transparent; color: var(--dim);
  font: inherit; text-align: center; cursor: pointer;
  transition: border-color .15s, background .15s, transform .15s;
}
.pz .pz-cas:hover { border-color: var(--t-borde, var(--border-2)); }
.pz .pz-cas.activo { border-color: var(--t, var(--blue)); box-shadow: 0 0 0 2px var(--t-soft, var(--blue-soft)); }
.pz .pz-cas-f { font-size: 13px; font-weight: 500; color: var(--text); white-space: nowrap; }
.pz .pz-cas-t { display: inline-flex; align-items: center; justify-content: center; gap: 3px; font-size: 10.5px; white-space: nowrap; color: var(--t, var(--dim)); }
.pz .pz-cas-n {
  position: absolute; top: 3px; right: 3px; min-width: 15px; height: 14px; padding: 0 4px; border-radius: 999px;
  display: grid; place-items: center; font-size: 9.5px; font-weight: 600; color: var(--cyan); background: var(--cyan-soft);
}
.pz .pz-cas[data-clave="vencido"] { background: var(--red-soft); border-color: var(--red-border); }
.pz .pz-cas[data-clave="vencido"] .pz-cas-f { color: var(--red); }
.pz .pz-cas[data-clave="ya"] { background: var(--violet-soft); }
.pz .pz-cas[data-clave="ya"] .pz-cas-f { color: var(--violet); }
.pz .pz-cas[data-clave="proximo"] .pz-cas-f { color: var(--blue); }
.pz .pz-cas[data-clave="tiempo"] .pz-cas-f { color: var(--muted); font-weight: 400; }
.pz .pz-cas[data-clave="confirmar"] { border: 1px dashed var(--border-2); }
.pz .pz-cas[data-clave="confirmar"] .pz-cas-f { color: var(--subtle); font-weight: 400; }
.pz .pz-cas[data-clave="sin_regla"] .pz-cas-f, .pz .pz-cas[data-clave="sin_desmolde"] .pz-cas-f { color: var(--subtle); }
.pz .pz-cas[data-clave="sin_regla"] .pz-cas-t, .pz .pz-cas[data-clave="sin_desmolde"] .pz-cas-t { color: var(--subtle); }
.pz .pz-cas.lleno { background: var(--t-soft); border-color: var(--t-borde); box-shadow: inset 3px 0 0 var(--t); }
.pz .pz-cas.lleno .pz-cas-t { font-weight: 600; }
.pz .pz-cas[data-clave="no_va"] .pz-cas-f, .pz .pz-cas[data-clave="no_va"] .pz-cas-t { color: var(--subtle); text-decoration: line-through; }
.pz .pz-cas.tarde { box-shadow: inset 3px 0 0 var(--t), inset 0 -2px 0 var(--red); }

@keyframes pz-entra { from { opacity: 0; transform: translateY(6px); } to { opacity: 1; transform: none; } }

/* ── Globos (portal) ── */
.pz-pop-fondo { position: fixed; inset: 0; z-index: 1200; pointer-events: none; }
.pz-pop {
  position: fixed; pointer-events: auto; max-height: min(560px, calc(100vh - 16px)); overflow-y: auto; overflow-x: hidden; overscroll-behavior: contain;
  display: grid; gap: 10px; padding: 12px 12px 14px;
  border: 1px solid var(--border-2); border-radius: 4px; background: var(--panel-solid);
  box-shadow: var(--elev-2, 0 18px 50px rgba(0,0,0,.35));
  font-family: 'Outfit', system-ui, sans-serif; color: var(--text);
  animation: pz-pop .18s cubic-bezier(.22,1,.36,1) both;
}
@keyframes pz-pop { from { opacity: 0; transform: translateY(-4px) scale(.98); } to { opacity: 1; transform: none; } }
.pz-pop .mono { font-family: 'JetBrains Mono', ui-monospace, monospace; font-variant-numeric: tabular-nums; }
.pz-pop-cab { display: flex; justify-content: space-between; align-items: flex-start; gap: 10px; }
.pz-pop-cab .cmp-btn-ic { width: 30px; height: 30px; flex-shrink: 0; }
.pz-pop-tit { font-size: 15px; font-weight: 600; }
.pz-pop-tit .mono { font-weight: 500; color: var(--dim); }
.pz-pop-sub { font-size: 12px; color: var(--dim); margin-top: 2px; }
.pz-pop-sub b { color: var(--text); font-weight: 600; }
.pz-pop-pend { font-size: 12px; font-weight: 500; padding: 6px 9px; border-radius: 3px; color: var(--t); background: var(--t-soft); border: 1px solid var(--t-borde); }
.pz-pop-pend[data-tono="neutro"] { color: var(--dim); }
.pz-pop-estados { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 4px; }
.pz-pop-estados button {
  min-height: 36px; padding: 0 4px; border: 1px solid var(--border); border-radius: 3px; background: var(--panel);
  color: var(--dim); font: inherit; font-size: 12px; font-weight: 600; cursor: pointer; transition: all .15s;
}
.pz-pop-estados button:hover:not(:disabled) { border-color: var(--t-borde); color: var(--t); }
.pz-pop-estados button.on { background: var(--t-soft); border-color: var(--t); color: var(--t); }
.pz-pop-estados button:disabled { cursor: default; opacity: .6; }
.pz-pop-campos { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
.pz-pop-campos label, .pz-pop-nota { display: grid; gap: 4px; }
.pz-pop-campos span, .pz-pop-nota span { font-size: 10.5px; font-weight: 500; letter-spacing: .14em; text-transform: uppercase; color: var(--dim); }
.pz-pop .ui-input { height: 34px; font-size: 13px; }
.pz-pop-items { display: grid; gap: 6px; padding-top: 10px; border-top: 1px solid var(--border); }
.pz-pop-items-cab { display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center; gap: 8px; font-size: 12px; color: var(--dim); }
.pz-pop-items-cab b { color: var(--cyan); }
.pz-pop-lista { width: 100%; justify-content: center; min-height: 38px; white-space: normal; text-align: center; }
.pz-pop > * { min-width: 0; }
.pz-pop-items ul { list-style: none; margin: 0; padding: 0; display: grid; }
.pz-pop-items li { display: grid; grid-template-columns: 38px minmax(0, 1fr); gap: 8px; padding: 4px 0; border-bottom: 1px solid var(--border); font-size: 12px; }
.pz-pop-items li:last-child { border-bottom: 0; }
.pz-pop-items li .mono { text-align: right; color: var(--dim); }
.pz-pop-items li span:last-child { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.pz-pop-tambien .pz-pop-items-cab b { color: var(--violet); }
.pz-pop-tambien li em { font-style: normal; color: var(--dim); }
.pz-pop-tambien .pz-pop-dim { display: block; font-size: 11.5px; line-height: 1.4; }
.pz-pop-dim { display: inline-flex; align-items: center; gap: 6px; font-size: 12px; color: var(--subtle); }
.pz-pop-resumen { display: flex; flex-wrap: wrap; gap: 4px; }
.pz-pop-resumen b { font-weight: 600; }
.pz-pop-acciones { display: grid; gap: 6px; }
.pz-pop-acciones .ui-btn { justify-content: flex-start; }

/* ── Columnas (diálogo) ── */
.pz-nueva { display: flex; flex-wrap: wrap; align-items: flex-end; gap: 10px; padding-bottom: 14px; margin-bottom: 12px; border-bottom: 1px solid var(--border); }
.pz-nueva-campo { display: grid; gap: 4px; flex: 1 1 220px; }
.pz-nueva-campo.chico { flex: 0 0 90px; }
.pz-nueva-campo span { font-size: 10.5px; font-weight: 500; letter-spacing: .14em; text-transform: uppercase; color: var(--dim); }
.pz-config { border-top: 1px solid var(--border); border-radius: 3px; }
.pz-cfg { border-collapse: collapse; width: 100%; min-width: max-content; font-size: 13px; }
.pz-cfg th { padding: 8px 6px; font-size: 10.5px; font-weight: 500; letter-spacing: .14em; text-transform: uppercase; color: var(--dim); text-align: left; border-bottom: 1px solid var(--border-2); white-space: nowrap; }
.pz-cfg th.c, .pz-cfg td.c { text-align: center; }
.pz-cfg td { padding: 5px 6px; border-bottom: 1px solid var(--border); vertical-align: middle; }
.pz-cfg .ui-input { height: 32px; font-size: 13px; }
.pz-cfg .pz-num { width: 58px; text-align: center; padding: 0 4px; }
.pz-cfg .pz-num::placeholder { color: var(--subtle); font-style: italic; }
.pz-cfg .pz-sel { width: 112px; }
.pz-cfg-orden { white-space: nowrap; }
.pz-cfg-orden .cmp-btn-ic, .pz-cfg td .cmp-btn-ic { width: 28px; height: 28px; }
.pz-cfg-lineas { display: flex; flex-wrap: wrap; gap: 3px; max-width: 260px; align-items: center; }
.pz-cfg-lineas button { min-height: 24px; padding: 0 6px; border: 1px solid var(--border); border-radius: 3px; background: transparent; color: var(--subtle); font: inherit; font-size: 11px; cursor: pointer; }
.pz-cfg-lineas button.on { color: var(--blue); border-color: var(--blue-border); background: var(--blue-soft); }

@media (max-width: 1200px) {
  .pz .pz-agenda { grid-template-columns: repeat(5, minmax(220px, 1fr)); overflow-x: auto; scrollbar-width: none; padding-bottom: 2px; }
}
@media (max-width: 640px) {
  .pz .pz-agenda { grid-template-columns: repeat(5, 78%); scroll-snap-type: x mandatory; }
  .pz .pz-carril { scroll-snap-align: start; max-height: 260px; }
  .pz .pz-banda { padding: 10px 14px; }
  .pz .pz-banda-nom { font-size: 20px; }
  .pz .pz-tabla th.pz-th-barco, .pz .pz-barco { min-width: 96px; }
  .pz .pz-barco small { white-space: normal; }
  .pz .pz-cas, .pz .pz-na { min-width: 72px; }
  .pz-pop { left: 0 !important; right: 0; top: auto !important; bottom: 0; width: auto !important; max-height: 78vh; border-radius: 12px 12px 0 0; padding-bottom: calc(14px + env(safe-area-inset-bottom)); }
}
`;
