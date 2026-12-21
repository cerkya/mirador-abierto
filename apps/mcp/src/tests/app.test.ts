import { describe, expect, it } from 'vitest';
import { appCon, conectar, fakeApi, json, llamar } from './harness.js';

const TOOLS = [
  'buscar_medicamento',
  'fuentes_de_datos',
  'obras_municipio',
  'paraderos_cercanos',
  'plata_municipio',
  'precios_corabastos',
  'revisar_empresa',
];

const initialize = {
  jsonrpc: '2.0',
  id: 1,
  method: 'initialize',
  params: {
    protocolVersion: '2025-06-18',
    capabilities: {},
    clientInfo: { name: 't', version: '0' },
  },
};

function post(ip: string, body: unknown = initialize, cabecera = 'CF-Connecting-IP') {
  return new Request('http://mcp.test/mcp', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/event-stream',
      [cabecera]: ip,
    },
    body: JSON.stringify(body),
  });
}

describe('MCP over Streamable HTTP', () => {
  it('lists every tool with a Spanish description and calls one end to end', async () => {
    const api = fakeApi({
      '/v1/precios': () => json({ fecha: '2026-11-27', fuente: 'corabastos-boletin', items: [] }),
    });
    const client = await conectar(appCon(api));
    const { tools } = await client.listTools();
    expect(tools.map((t) => t.name).sort()).toEqual(TOOLS);
    for (const t of tools) expect(t.description).toMatch(/[áéíóúñ¿]/);
    const r = await llamar(client, 'precios_corabastos', {});
    expect(r.isError).toBe(false);
    expect(r.datos).toMatchObject({ fecha: '2026-11-27', items: [] });
  });

  it('answers 405 to GET and DELETE on /mcp', async () => {
    const app = appCon(fakeApi({}));
    expect((await app.request('/mcp')).status).toBe(405);
    expect((await app.request('/mcp', { method: 'DELETE' })).status).toBe(405);
  });

  it('answers health without calling the API', async () => {
    const api = fakeApi({});
    const res = await appCon(api, { version: 'v9' }).request('/healthz');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ status: 'ok', version: 'v9' });
    expect(api.llamadas).toHaveLength(0);
  });

  it('refuses bodies over the size cap', async () => {
    const app = appCon(fakeApi({}));
    const res = await app.request(
      post('198.51.100.1', { ...initialize, relleno: 'x'.repeat(70_000) }),
    );
    expect(res.status).toBe(413);
  });

  it('limits each client IP per minute and lets other clients through', async () => {
    let t = Date.parse('2026-11-30T12:00:00Z');
    const app = appCon(fakeApi({}), { limitePorMinuto: 2, now: () => new Date(t) });
    expect((await app.request(post('198.51.100.1'))).status).toBe(200);
    expect((await app.request(post('198.51.100.1'))).status).toBe(200);
    const bloqueada = await app.request(post('198.51.100.1'));
    expect(bloqueada.status).toBe(429);
    expect(bloqueada.headers.get('Retry-After')).toBe('60');
    expect(await bloqueada.json()).toMatchObject({
      jsonrpc: '2.0',
      error: { message: 'Demasiadas consultas. Espera un minuto e intenta de nuevo.' },
    });
    expect((await app.request(post('198.51.100.2'))).status).toBe(200);
    t += 60_000;
    expect((await app.request(post('198.51.100.1'))).status).toBe(200);
  });

  it('never reads X-Forwarded-For, so a rotating first hop shares one bucket', async () => {
    const app = appCon(fakeApi({}), { limitePorMinuto: 1 });
    const xff = (ip: string) => post(ip, initialize, 'X-Forwarded-For');
    expect((await app.request(xff('198.51.100.5, 10.0.0.1'))).status).toBe(200);
    expect((await app.request(xff('198.51.100.6, 10.0.0.1'))).status).toBe(429);
    expect((await app.request(xff('198.51.100.7'))).status).toBe(429);
  });

  it('refuses JSON-RPC batches without calling the API', async () => {
    const api = fakeApi({ '/v1/plata': () => json({ plata: null, otras: [] }) });
    const app = appCon(api);
    const llamada = (id: number) => ({
      jsonrpc: '2.0',
      id,
      method: 'tools/call',
      params: { name: 'plata_municipio', arguments: { municipio: 'Cali' } },
    });
    const lote = Array.from({ length: 100 }, (_, i) => llamada(i + 1));
    const res = await app.request(post('198.51.100.20', lote));
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({
      jsonrpc: '2.0',
      error: {
        code: -32600,
        message: 'No se aceptan lotes de mensajes. Envía una consulta por solicitud.',
      },
      id: null,
    });
    expect((await app.request(post('198.51.100.20', [initialize]))).status).toBe(400);
    expect(api.llamadas).toHaveLength(0);
  });

  it('still lets a single message and a malformed body reach the MCP handler', async () => {
    const app = appCon(fakeApi({}));
    expect((await app.request(post('198.51.100.21'))).status).toBe(200);
    const roto = await app.request(
      new Request('http://mcp.test/mcp', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Accept: 'application/json, text/event-stream',
          'CF-Connecting-IP': '198.51.100.21',
        },
        body: '{no es json',
      }),
    );
    expect(roto.status).toBe(400);
    expect(await roto.json()).toMatchObject({ error: { code: -32700 } });
  });

  it('reports the commit set by the deployer in /healthz', async () => {
    const res = await appCon(fakeApi({}), { version: 'abc1234' }).request('/healthz');
    expect(await res.json()).toEqual({ status: 'ok', version: 'abc1234' });
  });

  it('runs the guards before the MCP handler', async () => {
    const app = appCon(fakeApi({}), {
      guards: [async (c) => c.json({ error: 'llave_requerida' }, 401)],
    });
    expect((await app.request(post('198.51.100.3'))).status).toBe(401);
  });
});
