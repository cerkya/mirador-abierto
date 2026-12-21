import { createServer } from 'node:http';
import { afterAll, beforeAll, expect, it } from 'vitest';
import { createHandler } from './handler.mjs';

const TOKEN = '0123456789abcdef0123456789abcdef';
const TM = 'https://gtfs.transmilenio.gov.co';
const reached = [];
let upstream;
let elsewhere;

function listen(handler) {
  return new Promise((resolve) => {
    const server = createServer(handler).listen(0, '127.0.0.1', () => resolve(server));
  });
}

beforeAll(async () => {
  elsewhere = await listen((req, res) => {
    reached.push(req.url);
    res.end('from another origin');
  });
  upstream = await listen((_, res) => {
    res.writeHead(302, { location: `http://127.0.0.1:${elsewhere.address().port}/elsewhere` });
    res.end();
  });
});

afterAll(() => {
  for (const server of [upstream, elsewhere]) {
    server.closeAllConnections();
    server.close();
  }
});

it('does not follow an upstream redirect off the allowlist', async () => {
  const base = `http://127.0.0.1:${upstream.address().port}`;
  const handler = createHandler({
    fetch: (url, init) => globalThis.fetch(url.replace(TM, base), init),
    env: { RELAY_TOKEN: TOKEN },
  });

  const res = await handler({
    rawPath: '/tm/positions.pb',
    rawQueryString: '',
    headers: { 'x-relay-token': TOKEN },
    requestContext: { http: { method: 'GET' } },
  });

  expect(reached).toEqual([]);
  expect([302, 502]).toContain(res.statusCode);
});
