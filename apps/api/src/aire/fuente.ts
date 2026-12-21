import { icaPm25 } from './ica.js';
import { leerRmcab } from './rmcab.js';
import type { AireDeps, EstacionAire, LecturaAire } from './types.js';

const VIGENCIA_MS = 10 * 60_000;
const ANTIGUEDAD_MAXIMA_MS = 3 * 60 * 60_000;
const ADELANTO_MAXIMO_MS = 60 * 60_000;

/**
 * Keeps RMCAB's latest readings for ten minutes, sharing one download between
 * requests that arrive together, and falls back to the last good readings when
 * RMCAB fails. Readings older than three hours are never served.
 */
export function createFuenteAire(deps: AireDeps, now: () => Date) {
  let ultima: { pedidaEn: number; lecturas: LecturaAire[] } | null = null;
  let enCurso: Promise<void> | null = null;

  async function refrescar(pedidaEn: number) {
    const lecturas = leerRmcab(await deps.descargar());
    if (lecturas?.length) ultima = { pedidaEn, lecturas };
  }

  return async function estaciones(): Promise<EstacionAire[] | null> {
    const ahora = now().getTime();
    if (!ultima || ahora - ultima.pedidaEn >= VIGENCIA_MS) {
      enCurso ??= refrescar(ahora)
        .catch(() => undefined)
        .finally(() => {
          enCurso = null;
        });
      await enCurso;
    }
    const vigentes = (ultima?.lecturas ?? [])
      .filter((l) => ahora - l.medidaEn <= ANTIGUEDAD_MAXIMA_MS)
      .filter((l) => l.medidaEn - ahora <= ADELANTO_MAXIMO_MS)
      .map(({ medidaEn: _, ...l }) => ({ ...l, ...icaPm25(l.pm25) }))
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    return vigentes.length ? vigentes : null;
  };
}
