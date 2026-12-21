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

async function pedir(app: ReturnType<typeof appWith>, headers: Record<string, string> = {}) {
  const res = await app.request('/v1/lugares', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    crudo,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

const NACIONAL = filaLugar({
  codigo: 'osm-r10307846',
  nombre: 'Universidad Nacional de Colombia',
  tipo: 'universidad',
  latitud: 4.6378264,
  longitud: -74.0847239,
  radio: 600,
  alias: ['la nacho', 'unal'],
});

async function lugares(filas: ReturnType<typeof filaLugar>[]) {
  const { json } = await pedir(appWith(conLugares(filas)));
  return json.lugares;
}

describe('GET /v1/lugares', () => {
  it('answers gzip JSON with generado and every contract field', async () => {
    const { res, json } = await pedir(
      appWith(conLugares([filaLugar({ alias: ['UPZ Chapinero'] }), NACIONAL])),
    );
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(res.headers.get('cache-control')).toBe('public, max-age=3600');
    expect(res.headers.get('etag')).toMatch(/^W\/"[0-9a-f]{32}"$/);
    expect(json).toEqual({
      generado: IMPORTADO_LUGARES.toISOString(),
      lugares: [
        {
          id: 'osm-n7661777476',
          nombre: 'Chapinero',
          tipo: 'barrio',
          lat: 4.636585,
          lon: -74.06502,
          alias: ['UPZ Chapinero'],
        },
        {
          id: 'osm-r10307846',
          nombre: 'Universidad Nacional de Colombia',
          tipo: 'universidad',
          lat: 4.637826,
          lon: -74.084724,
          radio: 600,
          alias: ['la nacho', 'unal'],
        },
      ],
    });
  });

  it('leaves radio and alias out when the row has none', async () => {
    expect(await lugares([filaLugar()])).toEqual([
      { id: 'osm-n7661777476', nombre: 'Chapinero', tipo: 'barrio', lat: 4.636585, lon: -74.06502 },
    ]);
  });

  it('lists the sitios by id, by code unit, so the ETag only changes when a sitio changes', async () => {
    const out = await lugares([
      filaLugar({ codigo: 'osm-w2' }),
      filaLugar({ codigo: 'mirador-zona-t' }),
      filaLugar({ codigo: 'osm-n10' }),
      filaLugar({ codigo: 'osm-n9' }),
    ]);
    expect(out.map((l: { id: string }) => l.id)).toEqual([
      'mirador-zona-t',
      'osm-n10',
      'osm-n9',
      'osm-w2',
    ]);
  });

  it('answers 304 when the phone already has the same sitios from an older import', async () => {
    let version = IMPORTADO_LUGARES;
    const app = appWith({ version: async () => version, filas: async () => [filaLugar()] });
    const etag = (await pedir(app)).res.headers.get('etag') as string;
    version = new Date('2026-12-20T08:30:00Z');
    const again = await pedir(app, { 'If-None-Match': etag });
    expect(again.res.status).toBe(304);
    expect(again.res.headers.get('etag')).toBe(etag);
    expect(again.crudo.length).toBe(0);
  });

  it('answers 200 with the new file when the ETag does not match', async () => {
    const { res, json } = await pedir(appWith(conLugares([filaLugar()])), {
      'If-None-Match': 'W/"viejo"',
    });
    expect(res.status).toBe(200);
    expect(json.lugares).toHaveLength(1);
  });

  it('answers 503 lugares_unavailable before the first good import', async () => {
    const { res, crudo } = await pedir(appWith(sinLugares));
    expect(res.status).toBe(503);
    expect(JSON.parse(crudo.toString('utf8'))).toEqual({ error: 'lugares_unavailable' });
  });

  it('answers 503 lugares_unavailable when the app has no places source', async () => {
    const { res, crudo } = await pedir(appWith());
    expect(res.status).toBe(503);
    expect(JSON.parse(crudo.toString('utf8'))).toEqual({ error: 'lugares_unavailable' });
  });

  it('answers 503 lugares_unavailable when the database fails', async () => {
    const roto: LugaresDeps = {
      version: async () => IMPORTADO_LUGARES,
      filas: async () => {
        throw new Error('db down');
      },
    };
    const { res, crudo } = await pedir(appWith(roto));
    expect(res.status).toBe(503);
    expect(JSON.parse(crudo.toString('utf8'))).toEqual({ error: 'lugares_unavailable' });
  });
});
