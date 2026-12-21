import type { ConteoMultas, Empresa, FichaEmpresa } from './types.js';

export type Veredicto = 'sfc' | 'sol' | 'noacc' | 'norenov' | 'cancelada' | 'none';
export type EstadoFuente = 'ok' | 'alerta' | 'no_aparece' | 'pendiente';
export type Fuente = { id: string; nombre: string; estado: EstadoFuente; detalle: string };

export type Resultado = { empresa: Empresa | null; veredicto: Veredicto; fuentes: Fuente[] };

const SIN_MULTAS = 'No tiene multas registradas.';
const SOLO_NOMBRE = ' Se busca solo por el nombre.';
const NO_APARECE = 'No está en este registro.';

function decidirRegistro(rues: Empresa | null, anio: number): Veredicto {
  if (!rues) return 'none';
  if (rues.estado !== 'ACTIVA') return 'cancelada';
  const renovado = rues.renovado ? Number(rues.renovado) : null;
  return renovado !== null && renovado >= anio - 1 ? 'noacc' : 'norenov';
}

function fuenteRues(rues: Empresa | null, veredicto: Veredicto): Fuente {
  const base = { id: 'rues', nombre: 'RUES · Cámara de Comercio' };
  if (!rues) return { ...base, estado: 'no_aparece', detalle: NO_APARECE };
  const lugar = rues.ciudad ? ` · ${rues.ciudad}` : '';
  if (rues.estado !== 'ACTIVA') return { ...base, estado: 'alerta', detalle: `Cancelada${lugar}` };
  if (!rues.renovado) {
    return { ...base, estado: 'alerta', detalle: `Activa, sin renovación registrada${lugar}` };
  }
  if (veredicto === 'norenov') {
    return {
      ...base,
      estado: 'alerta',
      detalle: `Activa, última renovación en ${rues.renovado}${lugar}`,
    };
  }
  return { ...base, estado: 'ok', detalle: `Activa, renovó en ${rues.renovado}${lugar}` };
}

function fuenteMultas(
  base: { id: string; nombre: string },
  { total, ultima }: ConteoMultas,
  nota = '',
): Fuente {
  if (total === 0) return { ...base, estado: 'ok', detalle: `${SIN_MULTAS}${nota}` };
  const cuenta = total === 1 ? '1 multa registrada' : `${total} multas registradas`;
  const anio = ultima?.slice(0, 4);
  const detalle = anio ? `${cuenta}, la última en ${anio}.` : `${cuenta}.`;
  return { ...base, estado: 'alerta', detalle: `${detalle}${nota}` };
}

function fuenteSupersolidaria(ficha: FichaEmpresa['supersolidaria']): Fuente {
  const base = { id: 'supersolidaria', nombre: 'Supersolidaria' };
  if (!ficha) return { ...base, estado: 'no_aparece', detalle: NO_APARECE };
  const ahorro = ficha.ahorro ? ' Puede recibir ahorros.' : '';
  return { ...base, estado: 'ok', detalle: `La vigila la Supersolidaria.${ahorro}` };
}

function fuenteSeguro(seguro: boolean): Fuente {
  const base = { id: 'fogafin', nombre: 'Fogafín / Fogacoop · seguro de depósitos' };
  if (!seguro) return { ...base, estado: 'no_aparece', detalle: NO_APARECE };
  return { ...base, estado: 'ok', detalle: 'Sus ahorros tienen seguro de depósitos.' };
}

export function armarFicha(nit: string, ficha: FichaEmpresa, anio: number): Resultado {
  const registro = decidirRegistro(ficha.rues, anio);
  const veredicto: Veredicto = ficha.sfc ? 'sfc' : ficha.supersolidaria?.ahorro ? 'sol' : registro;
  const empresa =
    ficha.rues ??
    (ficha.sfc
      ? {
          nit,
          dv: null,
          nombre: ficha.sfc.nombre,
          ciudad: ficha.sfc.ciudad,
          desde: null,
          estado: null,
          renovado: null,
        }
      : null);
  const sfc: Fuente = ficha.sfc
    ? {
        id: 'superfinanciera',
        nombre: 'Superfinanciera',
        estado: 'ok',
        detalle: 'La vigila la Superfinanciera.',
      }
    : {
        id: 'superfinanciera',
        nombre: 'Superfinanciera',
        estado: 'no_aparece',
        detalle: NO_APARECE,
      };
  return {
    empresa,
    veredicto,
    fuentes: [
      fuenteRues(ficha.rues, registro),
      sfc,
      fuenteSupersolidaria(ficha.supersolidaria),
      fuenteSeguro(ficha.seguro),
      fuenteMultas({ id: 'sic', nombre: 'SIC · sanciones' }, ficha.sic, SOLO_NOMBRE),
      fuenteMultas({ id: 'secop_multas', nombre: 'SECOP · multas' }, ficha.multas),
    ],
  };
}
