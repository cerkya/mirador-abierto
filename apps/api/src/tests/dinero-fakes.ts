import type { DineroDeps } from '../dinero/types.js';

const caida = async () => {
  throw new Error('sin red');
};

export const sinDinero: DineroDeps = { trm: caida, tasas: caida };

export const AHORA = new Date('2026-12-10T15:00:00Z');

export function filaTrm(valor = '3486.37', desde = '2026-12-10', hasta = desde) {
  return {
    valor,
    unidad: 'COP',
    vigenciadesde: `${desde}T00:00:00.000`,
    vigenciahasta: `${hasta}T00:00:00.000`,
  };
}

export function filaTasa(
  modalidad: string,
  interes: string,
  parcial: Record<string, unknown> = {},
) {
  return {
    resolucion: '1908',
    vigencia_desde: '2026-12-01T00:00:00.000',
    vigencia_hasta: '2026-12-31T00:00:00.000',
    interes_bancario_corriente: interes,
    modalidad,
    ...parcial,
  };
}

type Respuesta = unknown | Error;

function serie(respuestas: Respuesta[], contar: () => number, sumar: () => void) {
  return async () => {
    const r = respuestas[Math.min(contar(), respuestas.length - 1)];
    sumar();
    if (r instanceof Error) throw r;
    return r;
  };
}

export function conDinero(trm: Respuesta[], tasas: Respuesta[]) {
  const llamadas = { trm: 0, tasas: 0 };
  const deps: DineroDeps & { llamadas: typeof llamadas } = {
    llamadas,
    trm: serie(
      trm,
      () => llamadas.trm,
      () => {
        llamadas.trm += 1;
      },
    ),
    tasas: serie(
      tasas,
      () => llamadas.tasas,
      () => {
        llamadas.tasas += 1;
      },
    ),
  };
  return deps;
}
