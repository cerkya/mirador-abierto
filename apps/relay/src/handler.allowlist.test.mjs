import { randomBytes } from 'node:crypto';
import { gunzipSync } from 'node:zlib';
import { describe, expect, it, vi } from 'vitest';
import { createHandler, ROUTES } from './handler.mjs';

const TOKEN = '0123456789abcdef0123456789abcdef';
const TM = 'https://gtfs.transmilenio.gov.co';
const CATASTRO = 'https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services';
const WIFI = 'serviciospublicos/conectividad/MapServer/0/query';
const LANES = 'Mapa_Referencia/Mapa_Referencia/MapServer/19/query';
const TARGETS = {
  '/tm/tripupdates.pb': `${TM}/tripupdates.pb`,
  '/tm/positions.pb': `${TM}/positions.pb`,
  '/tm/alerts.pb': `${TM}/alerts.pb`,
  [`/catastro/${WIFI}`]: `${CATASTRO}/${WIFI}`,
  [`/catastro/${LANES}`]: `${CATASTRO}/${LANES}`,
};

function event(rawPath, { query = '', headers = {}, token = TOKEN } = {}) {
  return {
    version: '2.0',
    rawPath,
    rawQueryString: query,
    headers: { 'x-relay-token': token, ...headers },
    requestContext: { http: { method: 'GET', path: rawPath } },
  };
}

function upstream(body = 'feed', init = {}) {
  return vi.fn(async () => new Response(body, init));
}

function relay(fetch) {
  return createHandler({ fetch, env: { RELAY_TOKEN: TOKEN } });
}

describe('the allowlist is closed', () => {
  it('holds exactly the five documented routes', () => {
    expect(Object.fromEntries([...ROUTES].map(([path, route]) => [path, route.url]))).toEqual(
      TARGETS,
    );
  });

  it.each([
    '/TM/alerts.pb',
    `/CATASTRO/${WIFI}`,
    `/catastro/${WIFI.toLowerCase()}`,
    `/catastro/${WIFI};f=json`,
    `/catastro/${WIFI}?f=json`,
    `/catastro/${LANES}RelatedRecords`,
    '/catastro/@evil.example/x',
    '/tm/alerts.pb?x=1',
    '/tm/alerts.pb\u0000',
    '/tm\\alerts.pb',
    'https://gtfs.transmilenio.gov.co/alerts.pb',
    '//gtfs.transmilenio.gov.co/alerts.pb',
    '/http://169.254.169.254/latest/meta-data/',
    '__proto__',
    undefined,
    ['/tm/alerts.pb'],
  ])('answers 404 for rawPath %j and fetches nothing', async (rawPath) => {
    const fetch = upstream();
    const res = await relay(fetch)(event(rawPath, { query: 'f=json' }));
    expect(res.statusCode).toBe(404);
    expect(fetch).not.toHaveBeenCalled();
  });

  const HOSTILE_QUERIES = [
    '#@evil.example/',
    '@evil.example/',
    '//evil.example/',
    '\\\\evil.example\\',
    '/../../../../../admin',
    '?x=1',
    '%0d%0aHost:%20evil.example',
    '\r\nHost: evil.example\r\n\r\nGET / HTTP/1.1',
    'url=http://169.254.169.254/latest/meta-data/',
  ];

  it.each(
    Object.keys(TARGETS).flatMap((path) => HOSTILE_QUERIES.map((query) => [path, query])),
  )('fetches only the fixed upstream for %s with query %j', async (path, query) => {
    const fetch = upstream();
    await relay(fetch)(event(path, { query }));
    expect(fetch).toHaveBeenCalledTimes(1);
    const [url, init] = fetch.mock.calls[0];
    const parsed = new URL(url);
    expect(`${parsed.origin}${parsed.pathname}`).toBe(TARGETS[path]);
    expect(parsed.username + parsed.password + parsed.port).toBe('');
    expect(url).toBe(path.startsWith('/tm/') ? TARGETS[path] : `${TARGETS[path]}?${query}`);
    expect(init.headers).toEqual({ 'user-agent': 'Mirador/0.1 (+https://cerkya.com)' });
    expect(init.body).toBeUndefined();
  });
});

describe('the token comes first', () => {
  it.each([
    ['an array holding the token', [TOKEN]],
    ['a duplicated header joined by a comma', `${TOKEN},${TOKEN}`],
    ['the token with a trailing newline', `${TOKEN}\n`],
    ['the token in upper case', TOKEN.toUpperCase()],
    ['a prefix of the token', TOKEN.slice(0, -1)],
    ['a megabyte of text', 'a'.repeat(1024 * 1024)],
    ['an object', { toString: () => TOKEN }],
  ])('answers 401 to %s without calling upstream', async (_, token) => {
    const fetch = upstream();
    const res = await relay(fetch)(event('/tm/alerts.pb', { token }));
    expect(res.statusCode).toBe(401);
    expect(fetch).not.toHaveBeenCalled();
  });

  it('takes the token from neither the query string nor a mixed-case header', async () => {
    const fetch = upstream();
    const handler = relay(fetch);
    const inQuery = event('/tm/alerts.pb', { query: `x-relay-token=${TOKEN}&token=${TOKEN}` });
    const mixedCase = event('/tm/alerts.pb', { headers: { 'X-Relay-Token': TOKEN } });
    for (const e of [inQuery, mixedCase]) delete e.headers['x-relay-token'];
    expect((await handler(inQuery)).statusCode).toBe(401);
    expect((await handler(mixedCase)).statusCode).toBe(401);
    expect((await handler({ rawPath: '/tm/alerts.pb' })).statusCode).toBe(401);
    expect(fetch).not.toHaveBeenCalled();
  });
});

describe('the response fits a Function URL', () => {
  it('keeps the largest feed under the 6 MB payload limit, plain and gzipped', async () => {
    const feed = randomBytes(962 * 1024);
    for (const headers of [{}, { 'accept-encoding': 'gzip, deflate, x-gzip' }]) {
      const fetch = upstream(feed, { headers: { 'content-type': 'application/x-protobuf' } });
      const res = await relay(fetch)(event('/tm/tripupdates.pb', { headers }));
      expect(Buffer.byteLength(JSON.stringify(res))).toBeLessThan(6 * 1024 * 1024);
      const sent = Buffer.from(res.body, 'base64');
      const plain = res.headers['content-encoding'] === 'gzip' ? gunzipSync(sent) : sent;
      expect(plain.equals(feed)).toBe(true);
    }
  });

  it('sends only content-type, content-encoding and vary', async () => {
    const fetch = upstream('feed', {
      headers: {
        'content-type': 'application/x-protobuf',
        'content-length': '999',
        'content-encoding': 'br',
        'set-cookie': 'session=1',
        location: 'https://evil.example/',
        'x-relay-token': 'echoed',
      },
    });
    for (const headers of [{}, { 'accept-encoding': 'gzip' }]) {
      const res = await relay(fetch)(event('/tm/positions.pb', { headers }));
      const allowed = ['content-encoding', 'content-type', 'vary'];
      expect(Object.keys(res.headers).filter((name) => !allowed.includes(name))).toEqual([]);
      expect(res.headers['content-encoding']).toBe(headers['accept-encoding']);
    }
  });
});
