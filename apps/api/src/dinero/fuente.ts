import { leerTasas, leerTrm } from './superfinanciera.js';
import type { DineroDeps, Tasas, Trm } from './types.js';

const VIGENCIA_MS = 30 * 60_000;

type Guardado<T> = { valor: T; revisadoEn: number };

/** What `/v1/dinero` serves before it adds the sources. */
export type DatosDinero = { revisado: string; trm: Trm | null; tasas: Tasas | null };

/**
 * Keeps the newest TRM and interest rates for thirty minutes, sharing one download between
 * requests that arrive together. A source that fails keeps its last good value; a TRM never
 * goes back to an older day. While neither source has answered, every request asks again;
 * null until one does.
 */
export function createFuenteDinero(deps: DineroDeps, now: () => Date) {
  let trm: Guardado<Trm> | null = null;
  let tasas: Guardado<Tasas> | null = null;
  let pedidaEn: number | null = null;
  let enCurso: Promise<void> | null = null;

  async function refrescar(ahora: number) {
    pedidaEn = ahora;
    const [nuevaTrm, nuevasTasas] = await Promise.all([
      deps.trm().then(leerTrm, () => null),
      deps.tasas().then(leerTasas, () => null),
    ]);
    if (nuevaTrm && (!trm || nuevaTrm.fecha >= trm.valor.fecha))
      trm = { valor: nuevaTrm, revisadoEn: ahora };
    if (nuevasTasas && (!tasas || nuevasTasas.vigenciaDesde >= tasas.valor.vigenciaDesde))
      tasas = { valor: nuevasTasas, revisadoEn: ahora };
  }

  return async function dinero(): Promise<DatosDinero | null> {
    const ahora = now().getTime();
    if (pedidaEn === null || (!trm && !tasas) || ahora - pedidaEn >= VIGENCIA_MS) {
      enCurso ??= refrescar(ahora).finally(() => {
        enCurso = null;
      });
      await enCurso;
    }
    if (!trm && !tasas) return null;
    const revisadoEn = Math.max(trm?.revisadoEn ?? 0, tasas?.revisadoEn ?? 0);
    return {
      revisado: new Date(revisadoEn).toISOString(),
      trm: trm?.valor ?? null,
      tasas: tasas?.valor ?? null,
    };
  };
}
