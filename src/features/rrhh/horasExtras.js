const CORTE_LUNES_A_VIERNES = 16 * 60;
const INICIO_SABADO = 7 * 60;
const CORTE_SABADO = 13 * 60;
export const EXTRA_MINIMA_MIN = 30;
export const EXTRA_TOLERANCIA_MIN = 15;

const hora = (minutos) => `${String(minutos / 60).padStart(2, "0")}:00`;
export const EXTRA_DESDE = hora(CORTE_LUNES_A_VIERNES);
export const INICIO_CONTEO = hora(INICIO_SABADO);
export const SABADO_100_DESDE = hora(CORTE_SABADO);

function redondearExtra(minutos) {
  const bloques = Math.floor(minutos / EXTRA_MINIMA_MIN);
  if (bloques < 1) return 0;
  const resto = minutos % EXTRA_MINIMA_MIN;
  return (bloques + Number(resto >= EXTRA_MINIMA_MIN - EXTRA_TOLERANCIA_MIN)) * EXTRA_MINIMA_MIN;
}

export function calcularExtras({ diaSemana, entrada, salida, feriado, fichadaOpcional = false, ausencias = [] }) {
  if (feriado || diaSemana === 0 || salida == null) {
    return { extra: 0, sabado100: 0 };
  }
  if (diaSemana !== 6) {
    const inicio = entrada == null && fichadaOpcional ? CORTE_LUNES_A_VIERNES : entrada;
    const extra = inicio == null ? 0 : redondearExtra(Math.max(0, salida - Math.max(inicio, CORTE_LUNES_A_VIERNES)));
    return { extra, sabado100: 0 };
  }
  if (entrada == null) return { extra: 0, sabado100: 0 };

  function minutosEnTramo(desde, hasta) {
    const inicio = Math.max(entrada, desde);
    const fin = Math.min(salida, hasta);
    if (fin <= inicio) return 0;
    const fuera = ausencias.reduce((total, ausencia) =>
      total + Math.max(0, Math.min(fin, ausencia.hasta) - Math.max(inicio, ausencia.desde)), 0);
    return Math.max(0, fin - inicio - fuera);
  }

  return {
    extra: redondearExtra(minutosEnTramo(INICIO_SABADO, CORTE_SABADO)),
    sabado100: minutosEnTramo(CORTE_SABADO, salida),
  };
}
