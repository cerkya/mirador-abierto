import { gunzipSync } from 'node:zlib';
import { describe, expect, it, vi } from 'vitest';
import { createHandler } from './handler.mjs';

const TOKEN = 'a1b2c3d4e5f6';
const CATASTRO = 'https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services';

function event(rawPath, options = {}) {
  const { query = '', headers = {}, method = 'GET' } = options;
  const token = 'token' in options ? options.token : TOKEN;
  return {
    version: '2.0',
    rawPath,
    rawQueryString: query,
    headers: { ...(token === undefined ? {} : { 'x-relay-token': token }), ...headers },
    requestContext: { http: { method, path: rawPath } },
  };
}

function upstream(body = 'feed', init = {}) {
  return vi.fn(async () => new Response(body, init));
}

function relay(fetch, options = {}) {
  return createHandler({ fetch, env: { RELAY_TOKEN: TOKEN }, ...options });
}

function json(res) {
  return JSON.parse(res.body);
}

describe('token', () => {
  it.each([
    ['missing', undefined],
    ['wrong', 'nope'],
    ['empty', ''],
    ['longer', `${TOKEN}x`],
  ])('answers 401 without calling upstream when the token is %s', async (_, token) => {
    const fetch = upstream();
    const res = await relay(fetch)(event('/tm/alerts.pb', { token }));
    expect(res.statusCode).toBe(401);
    expect(json(res)).toEqual({ error: 'unauthorized' });
    expect(fetch).not.toHaveBeenCalled();
  });

  it('answers 401 to every request when RELAY_TOKEN is unset or empty', async () => {
    const fetch = upstream();
    for (const env of [{}, { RELAY_TOKEN: '' }]) {
      const handler = createHandler({ fetch, env });
      expect((await handler(event('/tm/alerts.pb', { token: '' }))).statusCode).toBe(401);
      expect((await handler(event('/tm/alerts.pb', { token: undefined }))).statusCode).toBe(401);
    }
    expect(fetch).not.toHaveBeenCalled();
  });

  it('checks the token before the path', async () => {
    const res = await relay(upstream())(event('/elsewhere', { token: 'nope' }));
    expect(res.statusCode).toBe(401);
  });
});

describe('allowlist', () => {
  it.each([
    '/',
    '/tm',
    '/tm/',
    '/tm/gtfs.zip',
    '/tm/../tm/alerts.pb',
    '/tm/alerts.pb/',
    '/tm/%61lerts.pb',
    '//tm/alerts.pb',
    '/catastro/',
    '/catastro/Mapa_Referencia/Mapa_Referencia/MapServer/18/query',
    '/catastro/Mapa_Referencia/Mapa_Referencia/MapServer/19',
    '/catastro/Mapa_Referencia/../serviciospublicos/conectividad/MapServer/0/query',
    '/catastro/Mapa_Referencia%2FMapa_Referencia/MapServer/19/query',
    '/catastro/Mapa_Referencia%2fMapa_Referencia/MapServer/19/query',
    '/catastro/serviciospublicos/conectividad/MapServer/0/query/../../1/query',
    '/https://example.com/tm/alerts.pb',
  ])('answers 404 for %s without calling upstream', async (path) => {
    const fetch = upstream();
    const res = await relay(fetch)(event(path));
    expect(res.statusCode).toBe(404);
    expect(json(res)).toEqual({ error: 'not_found' });
    expect(fetch).not.toHaveBeenCalled();
  });

  it('answers 405 to a method other than GET without calling upstream', async () => {
    const fetch = upstream();
    const res = await relay(fetch)(event('/tm/alerts.pb', { method: 'POST' }));
    expect(res.statusCode).toBe(405);
    expect(json(res)).toEqual({ error: 'method_not_allowed' });
    expect(fetch).not.toHaveBeenCalled();
  });
});

describe('upstream mapping', () => {
  it.each([
    'tripupdates',
    'positions',
    'alerts',
  ])('fetches /tm/%s.pb from gtfs.transmilenio.gov.co with the Mirador user agent', async (file) => {
    const fetch = upstream();
    await relay(fetch)(event(`/tm/${file}.pb`, { query: 'x=1' }));
    expect(fetch).toHaveBeenCalledTimes(1);
    const [url, init] = fetch.mock.calls[0];
    expect(url).toBe(`https://gtfs.transmilenio.gov.co/${file}.pb`);
    expect(init.headers).toEqual({ 'user-agent': 'Mirador/0.1 (+https://cerkya.com)' });
    expect(init.headers).not.toHaveProperty('x-relay-token');
  });

  it.each([
    'serviciospublicos/conectividad/MapServer/0/query',
    'Mapa_Referencia/Mapa_Referencia/MapServer/19/query',
  ])('fetches /catastro/%s from Catastro keeping the query string', async (path) => {
    const fetch = upstream('{}');
    const query = 'where=1%3D1&outFields=OBJECTID%2CRBICODIGO&resultOffset=0&f=json';
    await relay(fetch)(event(`/catastro/${path}`, { query }));
    expect(fetch.mock.calls[0][0]).toBe(`${CATASTRO}/${path}?${query}`);
  });

  it('fetches a Catastro path without a query string as is', async () => {
    const fetch = upstream('{}');
    await relay(fetch)(event('/catastro/serviciospublicos/conectividad/MapServer/0/query'));
    expect(fetch.mock.calls[0][0]).toBe(
      `${CATASTRO}/serviciospublicos/conectividad/MapServer/0/query`,
    );
  });
});

describe('response', () => {
  it('passes the upstream status, content type and body through as base64', async () => {
    const bytes = Buffer.from([0x0a, 0x00, 0xff, 0x12]);
    const fetch = upstream(bytes, {
      status: 200,
      headers: { 'content-type': 'application/x-protobuf', 'content-length': '4' },
    });
    const res = await relay(fetch)(event('/tm/positions.pb'));
    expect(res.statusCode).toBe(200);
    expect(res.isBase64Encoded).toBe(true);
    expect(Buffer.from(res.body, 'base64')).toEqual(bytes);
    expect(res.headers).toEqual({ 'content-type': 'application/x-protobuf' });
  });

  it.each([403, 500])('passes an upstream %i through', async (status) => {
    const fetch = upstream('Forbidden', { status, headers: { 'content-type': 'text/html' } });
    const res = await relay(fetch)(event('/tm/alerts.pb'));
    expect(res.statusCode).toBe(status);
    expect(res.headers['content-type']).toBe('text/html');
    expect(Buffer.from(res.body, 'base64').toString()).toBe('Forbidden');
  });

  it('gzips the body when the client accepts gzip', async () => {
    const fetch = upstream('feed bytes', { headers: { 'content-type': 'application/x-protobuf' } });
    const res = await relay(fetch)(
      event('/tm/tripupdates.pb', { headers: { 'accept-encoding': 'br, gzip;q=0.8' } }),
    );
    expect(res.headers).toEqual({
      'content-type': 'application/x-protobuf',
      'content-encoding': 'gzip',
      vary: 'accept-encoding',
    });
    expect(gunzipSync(Buffer.from(res.body, 'base64')).toString()).toBe('feed bytes');
  });

  it.each([
    ['identity', { 'accept-encoding': 'identity' }],
    ['gzip;q=0', { 'accept-encoding': 'br, gzip;q=0' }],
    ['no accept-encoding', {}],
  ])('leaves the body plain for %s', async (_, headers) => {
    const res = await relay(upstream('feed bytes'))(event('/tm/tripupdates.pb', { headers }));
    expect(res.headers['content-encoding']).toBeUndefined();
    expect(Buffer.from(res.body, 'base64').toString()).toBe('feed bytes');
  });

  it('answers 502 when upstream cannot be reached', async () => {
    const fetch = vi.fn(async () => {
      throw new TypeError('fetch failed');
    });
    const res = await relay(fetch)(event('/tm/alerts.pb'));
    expect(res.statusCode).toBe(502);
    expect(json(res)).toEqual({ error: 'upstream_unavailable' });
  });

  it('answers 502 when upstream fails while sending the body', async () => {
    const body = new ReadableStream({
      start(controller) {
        controller.enqueue(new Uint8Array([1, 2]));
        controller.error(new Error('connection reset'));
      },
    });
    const res = await relay(upstream(body))(event('/tm/alerts.pb'));
    expect(res.statusCode).toBe(502);
    expect(json(res)).toEqual({ error: 'upstream_unavailable' });
  });

  it('answers 502 when upstream takes longer than the timeout', async () => {
    const fetch = vi.fn(
      (_, init) =>
        new Promise((_, reject) => {
          init.signal.addEventListener('abort', () => reject(init.signal.reason));
        }),
    );
    const res = await relay(fetch, { timeoutMs: 20 })(event('/tm/alerts.pb'));
    expect(res.statusCode).toBe(502);
    expect(json(res)).toEqual({ error: 'upstream_unavailable' });
  });

  it('logs neither the token nor the query string', async () => {
    const log = vi.spyOn(console, 'error').mockImplementation(() => {});
    const info = vi.spyOn(console, 'log').mockImplementation(() => {});
    const fetch = vi.fn(async () => {
      throw new TypeError('fetch failed');
    });
    await relay(fetch)(
      event('/catastro/serviciospublicos/conectividad/MapServer/0/query', { query: 'secret=1' }),
    );
    const logged = JSON.stringify([...log.mock.calls, ...info.mock.calls]);
    expect(logged).not.toContain(TOKEN);
    expect(logged).not.toContain('secret');
    log.mockRestore();
    info.mockRestore();
  });
});
