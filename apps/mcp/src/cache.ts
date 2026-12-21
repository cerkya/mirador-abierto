import type { Upstream } from './upstream.js';

const UN_DIA_MS = 24 * 60 * 60 * 1000;
const REINTENTO_MS = 10 * 60 * 1000;

/** Keeps one copy of a catalog endpoint, refreshed at most once a day with its ETag; after a failed refresh the old copy answers for ten more minutes. */
export function createCacheCatalogo<T>(upstream: Upstream, ruta: string, now: () => Date) {
  let copia: { datos: T; etag: string | null; en: number } | null = null;
  let enCurso: Promise<T> | null = null;

  async function refrescar(): Promise<T> {
    try {
      const r = await upstream.catalogo<T>(ruta, copia?.etag ?? null);
      const ahora = now().getTime();
      if (r.tipo === 'igual' && copia) {
        copia = { ...copia, en: ahora };
        return copia.datos;
      }
      if (r.tipo === 'igual') throw new Error('304 without a copy');
      copia = { datos: r.datos, etag: r.etag, en: ahora };
      return r.datos;
    } catch (e) {
      if (!copia) throw e;
      copia = { ...copia, en: now().getTime() - UN_DIA_MS + REINTENTO_MS };
      return copia.datos;
    }
  }

  return function obtener(): Promise<T> {
    if (copia && now().getTime() - copia.en < UN_DIA_MS) return Promise.resolve(copia.datos);
    enCurso ??= refrescar().finally(() => {
      enCurso = null;
    });
    return enCurso;
  };
}
