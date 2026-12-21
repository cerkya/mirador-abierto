import { textoDe } from '../secop/limpieza.js';
import type { ConsultaPlata } from './types.js';

const ANIO = /^\d{4}$/;
const DESFASE_BOGOTA_MS = 5 * 60 * 60 * 1000;

/** Calendar year in America/Bogota (UTC-5, no daylight saving). */
export function anioBogota(ahora: Date): number {
  return new Date(ahora.getTime() - DESFASE_BOGOTA_MS).getUTCFullYear();
}

export function parseConsultaPlata(
  query: { ciudad?: string; anio?: string },
  ahora: Date,
): ConsultaPlata | null {
  const ciudad = textoDe(query.ciudad, 3);
  if (!ciudad) return null;
  const actual = anioBogota(ahora);
  if (query.anio === undefined) return { ciudad, anio: actual };
  if (!ANIO.test(query.anio)) return null;
  const anio = Number(query.anio);
  return anio === actual || anio === actual - 1 ? { ciudad, anio } : null;
}
