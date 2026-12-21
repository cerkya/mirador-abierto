import type { Context } from 'hono';

export type EntradaGzip = { etag: string; cuerpo: Uint8Array<ArrayBuffer> };

export function coincideEtag(cabecera: string | undefined, etag: string): boolean {
  if (!cabecera) return false;
  const propio = etag.replace(/^W\//, '');
  return cabecera
    .split(',')
    .map((e) => e.trim().replace(/^W\//, ''))
    .some((e) => e === '*' || e === propio);
}

/** Answers with a cached gzipped JSON file, or 304 when the client already has it. */
export function responderGzip(c: Context, entrada: EntradaGzip) {
  const cabeceras = {
    ETag: entrada.etag,
    'Cache-Control': 'public, max-age=3600',
    Vary: 'Accept-Encoding',
  };
  if (coincideEtag(c.req.header('If-None-Match'), entrada.etag)) {
    return c.body(null, 304, cabeceras);
  }
  return c.body(entrada.cuerpo, 200, {
    ...cabeceras,
    'Content-Type': 'application/json; charset=UTF-8',
    'Content-Encoding': 'gzip',
  });
}
