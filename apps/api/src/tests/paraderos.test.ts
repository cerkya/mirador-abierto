import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { ParaderosDeps } from '../paraderos/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { conFilas, fila, IMPORTADO, sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(paraderos: ParaderosDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
  });
}

async function pedir(app: ReturnType<typeof appWith>, headers: Record<string, string> = {}) {
  const res = await app.request('/v1/paraderos', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    crudo,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

async function paraderos(filas: ReturnType<typeof fila>[]) {
  const { json } = await pedir(appWith(conFilas(filas)));
  return json.paraderos;
}

describe('GET /v1/paraderos', () => {
  it('answers gzip JSON with generado and every contract field', async () => {
    const { res, json } = await pedir(appWith(conFilas([fila()])));
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(res.headers.get('cache-control')).toBe('public, max-age=3600');
    expect(res.headers.get('vary')).toBe('Accept-Encoding');
    expect(json).toEqual({
      generado: IMPORTADO.toISOString(),
      paraderos: [
        {
          id: 'zonal-005A13',
          nombre: 'Instituto Nacional de Cancerología',
          tipo: 'zonal',
          lat: 4.588804,
          lon: -74.084053,
          direccion: 'AC 1 - KR 9',
        },
      ],
    });
  });

  it('leaves direccion out when the source has none', async () => {
    const [p] = await paraderos([fila({ direccion: null })]);
    expect(p).not.toHaveProperty('direccion');
    const [q] = await paraderos([fila({ direccion: '   ' })]);
    expect(q).not.toHaveProperty('direccion');
  });

  it('lists troncal stations first, then by id', async () => {
    const out = await paraderos([
      fila({ codigo: '900A01' }),
      fila({ codigo: '100A01' }),
      fila({ codigo: '10000', tipo: 'troncal', nombre: 'Portal 20 de Julio' }),
      fila({ codigo: '03000', tipo: 'troncal', nombre: 'Portal Suba' }),
    ]);
    expect(out.map((p: { id: string }) => p.id)).toEqual([
      'troncal-03000',
      'troncal-10000',
      'zonal-100A01',
      'zonal-900A01',
    ]);
  });

  it('trims names and drops stops without a name', async () => {
    const out = await paraderos([
      fila({ codigo: 'A', nombre: '  Br.   San  Bernardo ' }),
      fila({ codigo: 'B', nombre: '   ' }),
    ]);
    expect(out.map((p: { nombre: string }) => p.nombre)).toEqual(['Br. San Bernardo']);
  });

  it.each([
    [{ latitud: Number.NaN }],
    [{ longitud: Number.POSITIVE_INFINITY }],
    [{ latitud: 91 }],
    [{ longitud: -181 }],
  ])('drops a stop with impossible coordinates %j', async (parcial) => {
    expect(await paraderos([fila(parcial)])).toEqual([]);
  });

  it('answers 503 when nothing has been imported yet', async () => {
    const { res, crudo } = await pedir(appWith(sinParaderos));
    expect(res.status).toBe(503);
    expect(JSON.parse(crudo.toString('utf8'))).toEqual({ error: 'paraderos_unavailable' });
  });

  it('answers 503 when the database fails', async () => {
    const roto: ParaderosDeps = {
      version: async () => IMPORTADO,
      filas: async () => {
        throw new Error('db down');
      },
    };
    const { res } = await pedir(appWith(roto));
    expect(res.status).toBe(503);
  });

  it('answers 503 when the version lookup fails', async () => {
    const roto: ParaderosDeps = {
      version: async () => {
        throw new Error('db down');
      },
      filas: async () => [fila()],
    };
    expect((await pedir(appWith(roto))).res.status).toBe(503);
  });
});

describe('GET /v1/paraderos caching', () => {
  it('sends a weak ETag and answers 304 with no body when it matches', async () => {
    const app = appWith(conFilas([fila()]));
    const etag = (await pedir(app)).res.headers.get('etag') as string;
    expect(etag).toMatch(/^W\/"[0-9a-f]{32}"$/);
    const again = await pedir(app, { 'If-None-Match': etag });
    expect(again.res.status).toBe(304);
    expect(again.crudo.length).toBe(0);
    expect(again.res.headers.get('etag')).toBe(etag);
    expect(again.res.headers.get('cache-control')).toBe('public, max-age=3600');
  });

  it.each([
    ['a list with the tag', (e: string) => `"otro", ${e}`],
    ['the strong form of the tag', (e: string) => e.replace('W/', '')],
    ['a star', () => '*'],
  ])('answers 304 for %s', async (_nombre, cabecera) => {
    const app = appWith(conFilas([fila()]));
    const etag = (await pedir(app)).res.headers.get('etag') as string;
    expect((await pedir(app, { 'If-None-Match': cabecera(etag) })).res.status).toBe(304);
  });

  it('answers 200 with the body for a different tag', async () => {
    const { res, json } = await pedir(appWith(conFilas([fila()])), { 'If-None-Match': '"viejo"' });
    expect(res.status).toBe(200);
    expect(json.paraderos).toHaveLength(1);
  });

  it('keeps the ETag when a later import brings the same stops', async () => {
    let version = IMPORTADO;
    const filas = [
      fila(),
      fila({ codigo: '10000', tipo: 'troncal', nombre: 'Portal 20 de Julio' }),
    ];
    const app = appWith({ version: async () => version, filas: async () => filas });
    const primera = await pedir(app);
    version = new Date('2026-11-30T07:00:00Z');
    const segunda = await pedir(app, {
      'If-None-Match': primera.res.headers.get('etag') as string,
    });
    expect(segunda.res.status).toBe(304);
    const completa = await pedir(app);
    expect(completa.res.headers.get('etag')).toBe(primera.res.headers.get('etag'));
    expect(completa.json.generado).toBe('2026-11-30T07:00:00.000Z');
  });

  it('changes the ETag when a stop changes or moves', async () => {
    let filas = [fila()];
    let version = IMPORTADO;
    const app = appWith({ version: async () => version, filas: async () => filas });
    const antes = (await pedir(app)).res.headers.get('etag');
    version = new Date('2026-11-30T07:00:00Z');
    filas = [fila({ longitud: -74.0841 })];
    const movida = await pedir(app);
    expect(movida.res.headers.get('etag')).not.toBe(antes);
    version = new Date('2026-12-01T07:00:00Z');
    filas = [fila({ longitud: -74.0841 }), fila({ codigo: 'Z' })];
    const mas = await pedir(app);
    expect(mas.res.headers.get('etag')).not.toBe(movida.res.headers.get('etag'));
  });

  it('builds the file once per import, even for requests that arrive together', async () => {
    let lecturas = 0;
    const app = appWith({
      version: async () => IMPORTADO,
      filas: async () => {
        lecturas += 1;
        return [fila()];
      },
    });
    await Promise.all([pedir(app), pedir(app), pedir(app)]);
    await pedir(app);
    await pedir(app, { 'If-None-Match': '*' });
    expect(lecturas).toBe(1);
  });

  it('retries the build after a failure', async () => {
    let intento = 0;
    const app = appWith({
      version: async () => IMPORTADO,
      filas: async () => {
        intento += 1;
        if (intento === 1) throw new Error('db down');
        return [fila()];
      },
    });
    expect((await pedir(app)).res.status).toBe(503);
    expect((await pedir(app)).res.status).toBe(200);
  });
});

describe('other routes keep working next to /v1/paraderos', () => {
  it('still answers /v1, /healthz and unknown paths', async () => {
    const app = appWith(sinParaderos);
    expect(await (await app.request('/v1')).json()).toEqual({ name: 'mirador', version: 't' });
    expect((await app.request('/healthz')).status).toBe(200);
    const missing = await app.request('/v1/paraderos/xyz');
    expect(missing.status).toBe(404);
    expect(await missing.json()).toEqual({ error: 'not_found' });
  });
});
