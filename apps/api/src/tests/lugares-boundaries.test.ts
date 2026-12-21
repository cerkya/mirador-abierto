import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { LugaresDeps } from '../lugares/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { conLugares, filaLugar, IMPORTADO_LUGARES, sinLugares } from './lugares-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(lugares?: LugaresDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    lugares,
  });
}

async function pedir(
  app: ReturnType<typeof appWith>,
  path = '/v1/lugares',
  headers: Record<string, string> = {},
) {
  const res = await app.request(path, { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    crudo,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

const FILAS = [
  filaLugar({ radio: 600, alias: ['la nacho'] }),
  filaLugar({ codigo: 'osm-n1', radio: null, alias: [] }),
];

describe('/v1/lugares boundaries', () => {
  it('ignores any query string; typed text in the URL changes nothing', async () => {
    const app = appWith(conLugares(FILAS));
    const a = await pedir(app);
    const b = await pedir(
      app,
      '/v1/lugares?texto=hospital%20san%20ignacio&lat=4.7&lon=-74.1&token=abc',
    );
    expect(b.res.status).toBe(200);
    expect(b.crudo.equals(a.crudo)).toBe(true);
    expect(b.res.headers.get('etag')).toBe(a.res.headers.get('etag'));
  });

  it('POST with a body is not a route', async () => {
    const res = await appWith(conLugares(FILAS)).request('/v1/lugares', {
      method: 'POST',
      body: '{"texto":"x"}',
      headers: { 'content-type': 'application/json' },
    });
    expect(res.status).toBe(404);
  });

  it('304 for If-None-Match: *, the strong form, and a stale entry in a list', async () => {
    const app = appWith(conLugares(FILAS));
    const etag = (await pedir(app)).res.headers.get('etag') as string;
    const fuerte = etag.replace(/^W\//, '');
    expect((await pedir(app, '/v1/lugares', { 'If-None-Match': '*' })).res.status).toBe(304);
    expect((await pedir(app, '/v1/lugares', { 'If-None-Match': fuerte })).res.status).toBe(304);
    expect(
      (await pedir(app, '/v1/lugares', { 'If-None-Match': `W/"viejo", ${etag}` })).res.status,
    ).toBe(304);
  });

  it('If-None-Match cannot turn the 503 into a 304', async () => {
    const res = await appWith(sinLugares).request('/v1/lugares', {
      headers: { 'If-None-Match': '*' },
    });
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'lugares_unavailable' });
  });

  it('serves gzip whatever Accept-Encoding says, like /v1/paraderos and /v1/wifi', async () => {
    const res = await appWith(conLugares(FILAS)).request('/v1/lugares', {
      headers: { 'Accept-Encoding': 'identity' },
    });
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('cache-control')).toBe('public, max-age=3600');
  });

  it('a row carries only the contract keys, radio and alias only when present', async () => {
    const { json } = await pedir(appWith(conLugares(FILAS)));
    expect(Object.keys(json).sort()).toEqual(['generado', 'lugares']);
    const porId = Object.fromEntries(json.lugares.map((l: { id: string }) => [l.id, l]));
    expect(Object.keys(porId['osm-n7661777476']).sort()).toEqual([
      'alias',
      'id',
      'lat',
      'lon',
      'nombre',
      'radio',
      'tipo',
    ]);
    expect(Object.keys(porId['osm-n1']).sort()).toEqual(['id', 'lat', 'lon', 'nombre', 'tipo']);
  });

  it('the ETag hashes the list only: a no-change import keeps it, generado moves', async () => {
    let version = IMPORTADO_LUGARES;
    const app = appWith({ version: async () => version, filas: async () => [filaLugar()] });
    const first = await pedir(app);
    version = new Date('2026-12-20T08:30:00Z');
    const second = await pedir(app);
    expect(second.res.headers.get('etag')).toBe(first.res.headers.get('etag'));
    expect(second.json.generado).toBe('2026-12-20T08:30:00.000Z');
  });
});
