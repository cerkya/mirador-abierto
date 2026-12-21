import { createHash, timingSafeEqual } from 'node:crypto';
import { gzipSync } from 'node:zlib';

const TRANSMILENIO = 'https://gtfs.transmilenio.gov.co';
const CATASTRO = 'https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services';
const CATASTRO_PATHS = [
  'serviciospublicos/conectividad/MapServer/0/query',
  'Mapa_Referencia/Mapa_Referencia/MapServer/19/query',
];
const USER_AGENT = 'Mirador/0.1 (+https://cerkya.com)';
const TIMEOUT_MS = 10_000;

/**
 * Relay paths and the upstream each one fetches. `query` tells whether the request's query
 * string is passed on. Any other path answers 404.
 *
 * @type {Map<string, {url: string, query: boolean}>}
 */
export const ROUTES = new Map();
for (const file of ['tripupdates', 'positions', 'alerts']) {
  ROUTES.set(`/tm/${file}.pb`, { url: `${TRANSMILENIO}/${file}.pb`, query: false });
}
for (const path of CATASTRO_PATHS) {
  ROUTES.set(`/catastro/${path}`, { url: `${CATASTRO}/${path}`, query: true });
}

function digest(value) {
  return createHash('sha256').update(value).digest();
}

function authorized(given, expected) {
  if (!expected || typeof given !== 'string') return false;
  return timingSafeEqual(digest(given), digest(expected));
}

function acceptsGzip(header) {
  return (header ?? '').split(',').some((part) => {
    const [coding, ...params] = part.trim().toLowerCase().split(';');
    const q = params.map((p) => p.trim()).find((p) => p.startsWith('q='));
    return coding.trim() === 'gzip' && (!q || Number(q.slice(2)) > 0);
  });
}

function error(statusCode, code) {
  return {
    statusCode,
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ error: code }),
    isBase64Encoded: false,
  };
}

/**
 * Builds the Lambda Function URL handler (payload format 2.0).
 *
 * @param {object} [options]
 * @param {typeof fetch} [options.fetch] fetches upstream; defaults to the global fetch.
 * @param {Record<string, string | undefined>} [options.env] holds `RELAY_TOKEN`; defaults to
 *   `process.env`, read on every request.
 * @param {number} [options.timeoutMs] aborts an upstream request, body included, after this long.
 */
export function createHandler({
  fetch = globalThis.fetch,
  env = process.env,
  timeoutMs = TIMEOUT_MS,
} = {}) {
  return async (event) => {
    const headers = event.headers ?? {};
    if (!authorized(headers['x-relay-token'], env.RELAY_TOKEN)) return error(401, 'unauthorized');
    const route = ROUTES.get(event.rawPath);
    if (!route) return error(404, 'not_found');
    if (event.requestContext?.http?.method !== 'GET') return error(405, 'method_not_allowed');

    const url =
      route.query && event.rawQueryString ? `${route.url}?${event.rawQueryString}` : route.url;
    let upstream;
    let body;
    try {
      upstream = await fetch(url, {
        headers: { 'user-agent': USER_AGENT },
        redirect: 'manual',
        signal: AbortSignal.timeout(timeoutMs),
      });
      body = Buffer.from(await upstream.arrayBuffer());
    } catch (e) {
      console.error(
        JSON.stringify({
          path: event.rawPath,
          upstream: 'failed',
          error: e instanceof Error ? e.name : 'unknown',
        }),
      );
      return error(502, 'upstream_unavailable');
    }

    const out = {};
    const type = upstream.headers.get('content-type');
    if (type) out['content-type'] = type;
    if (acceptsGzip(headers['accept-encoding'])) {
      body = gzipSync(body);
      out['content-encoding'] = 'gzip';
      out.vary = 'accept-encoding';
    }
    return {
      statusCode: upstream.status,
      headers: out,
      body: body.toString('base64'),
      isBase64Encoded: true,
    };
  };
}

/** The Lambda entry point: `handler.handler`. */
export const handler = createHandler();
