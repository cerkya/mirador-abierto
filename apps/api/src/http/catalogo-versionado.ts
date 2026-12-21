import { createHash } from 'node:crypto';
import { promisify } from 'node:util';
import { gzip } from 'node:zlib';
import type { EntradaGzip } from './gzip-json.js';

const gzipAsync = promisify(gzip);

/**
 * Packs a list as gzipped `{"generado": ..., "<clave>": [...]}`. The ETag hashes the
 * list only, so a nightly import that changed nothing keeps every phone's copy current.
 */
export async function empaquetarLista(
  clave: string,
  lista: unknown[],
  generado: Date,
): Promise<EntradaGzip> {
  const json = JSON.stringify(lista);
  const etag = `W/"${createHash('sha256').update(json).digest('hex').slice(0, 32)}"`;
  const cuerpo = `{"generado":${JSON.stringify(generado.toISOString())},${JSON.stringify(clave)}:${json}}`;
  return { etag, cuerpo: Uint8Array.from(await gzipAsync(cuerpo, { level: 9 })) };
}

/**
 * Serves a file built from the latest successful import, rebuilding it only when the
 * import date changes and sharing one build between requests that arrive together.
 */
export function createCatalogoVersionado<T = EntradaGzip>(
  version: () => Promise<Date | null>,
  construir: (generado: Date) => Promise<T>,
) {
  let listo: { clave: number; entrada: T } | null = null;
  let enCurso: { clave: number; promesa: Promise<T> } | null = null;

  return async function obtener(): Promise<T | null> {
    const generado = await version();
    if (!generado) return null;
    const clave = generado.getTime();
    if (listo?.clave === clave) return listo.entrada;
    if (enCurso?.clave === clave) return enCurso.promesa;
    const promesa = construir(generado)
      .then((entrada) => {
        listo = { clave, entrada };
        return entrada;
      })
      .finally(() => {
        if (enCurso?.promesa === promesa) enCurso = null;
      });
    enCurso = { clave, promesa };
    return promesa;
  };
}
