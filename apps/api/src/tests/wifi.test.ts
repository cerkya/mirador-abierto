import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { WifiDeps } from '../wifi/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { conWifi, filaWifi, IMPORTADO_WIFI, sinWifi } from './wifi-fakes.js';

const BOGOTA = 'Secretaría General de la Alcaldía Mayor de Bogotá';

function appWith(wifi: WifiDeps) {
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
    wifi,
    activas: sinActivas,
  });
}

async function pedir(app: ReturnType<typeof appWith>, headers: Record<string, string> = {}) {
  const res = await app.request('/v1/wifi', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    crudo,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

async function puntos(filas: ReturnType<typeof filaWifi>[]) {
  const { json } = await pedir(appWith(conWifi(filas)));
  return json.puntos;
}

describe('GET /v1/wifi', () => {
  it('answers gzip JSON with generado and every contract field', async () => {
    const { res, json } = await pedir(appWith(conWifi([filaWifi()])));
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(res.headers.get('cache-control')).toBe('public, max-age=3600');
    expect(res.headers.get('etag')).toMatch(/^W\/"[0-9a-f]{32}"$/);
    expect(json).toEqual({
      generado: IMPORTADO_WIFI.toISOString(),
      puntos: [
        {
          id: '41',
          nombre: 'Parque de los Novios',
          lat: 4.658123,
          lon: -74.071988,
          direccion: 'Calle 63 # 45-10',
          fuente: BOGOTA,
        },
      ],
    });
  });

  it('serves Bogotá-only rows as the same points as before, each credited to Bogotá', async () => {
    const out = await puntos([
      filaWifi({ codigo: '41' }),
      filaWifi({ codigo: '7', nombre: 'Biblioteca Virgilio Barco', direccion: null }),
    ]);
    expect(out).toEqual([
      {
        id: '41',
        nombre: 'Parque de los Novios',
        lat: 4.658123,
        lon: -74.071988,
        direccion: 'Calle 63 # 45-10',
        fuente: BOGOTA,
      },
      {
        id: '7',
        nombre: 'Biblioteca Virgilio Barco',
        lat: 4.658123,
        lon: -74.071988,
        fuente: BOGOTA,
      },
    ]);
  });

  it('serves every wifi source, each point credited to its publisher', async () => {
    const out = await puntos([
      filaWifi({ codigo: '41' }),
      filaWifi({
        codigo: 'pereira:row-1',
        latitud: 4.740152,
        longitud: -75.712668,
        fuente: 'pereira-zonas-wifi',
      }),
      filaWifi({
        codigo: 'cali:001',
        latitud: 3.38625,
        longitud: -76.52961,
        fuente: 'cali-zonas-wifi',
      }),
      filaWifi({
        codigo: 'risaralda:row-1',
        latitud: 5.10562,
        longitud: -75.94199,
        fuente: 'risaralda-zonas-wifi',
      }),
    ]);
    expect(out.map((p: { id: string; fuente: string }) => [p.id, p.fuente])).toEqual([
      ['41', BOGOTA],
      ['cali:001', 'Alcaldía de Santiago de Cali'],
      ['pereira:row-1', 'Alcaldía de Pereira'],
      ['risaralda:row-1', 'Gobernación de Risaralda'],
    ]);
  });

  it('drops a row from a source the catalog does not know', async () => {
    expect(await puntos([filaWifi({ fuente: 'desconocida-zonas-wifi' })])).toEqual([]);
  });

  it('drops a department point within 25 m of a city point and keeps it farther away', async () => {
    const cali = { latitud: 3.38625, longitud: -76.52961, fuente: 'cali-zonas-wifi' };
    const pereira = { latitud: 4.740152, longitud: -75.712668, fuente: 'pereira-zonas-wifi' };
    const out = await puntos([
      filaWifi({ codigo: 'cali:001', ...cali }),
      filaWifi({
        codigo: 'valle:cerca',
        ...cali,
        latitud: cali.latitud + 0.0002,
        fuente: 'valle-del-cauca-zonas-wifi',
      }),
      filaWifi({
        codigo: 'valle:lejos',
        ...cali,
        latitud: cali.latitud + 0.0003,
        fuente: 'valle-del-cauca-zonas-wifi',
      }),
      filaWifi({ codigo: 'pereira:1', ...pereira }),
      filaWifi({ codigo: 'risaralda:igual', ...pereira, fuente: 'risaralda-zonas-wifi' }),
      filaWifi({
        codigo: 'risaralda:otro',
        latitud: 5.10562,
        longitud: -75.94199,
        fuente: 'risaralda-zonas-wifi',
      }),
    ]);
    expect(out.map((p: { id: string }) => p.id)).toEqual([
      'cali:001',
      'pereira:1',
      'risaralda:otro',
      'valle:lejos',
    ]);
  });

  it('keeps two city points that sit together and department points with no city nearby', async () => {
    const out = await puntos([
      filaWifi({ codigo: '41' }),
      filaWifi({ codigo: 'zipaquira:1', fuente: 'zipaquira-zonas-wifi' }),
      filaWifi({
        codigo: 'casanare:1',
        latitud: 5.16815,
        longitud: -72.55023,
        fuente: 'casanare-zonas-wifi',
      }),
    ]);
    expect(out.map((p: { id: string }) => p.id)).toEqual(['41', 'casanare:1', 'zipaquira:1']);
  });

  it('leaves direccion out when the source has none and drops points without a name', async () => {
    const out = await puntos([
      filaWifi({ codigo: '1', direccion: null }),
      filaWifi({ codigo: '2', nombre: '  ' }),
      filaWifi({ codigo: '3', nombre: ' Biblioteca   Virgilio Barco ', direccion: '   ' }),
    ]);
    expect(out).toEqual([
      { id: '1', nombre: 'Parque de los Novios', lat: 4.658123, lon: -74.071988, fuente: BOGOTA },
      {
        id: '3',
        nombre: 'Biblioteca Virgilio Barco',
        lat: 4.658123,
        lon: -74.071988,
        fuente: BOGOTA,
      },
    ]);
  });

  it.each([
    [{ latitud: Number.NaN }],
    [{ longitud: Number.POSITIVE_INFINITY }],
    [{ latitud: 91 }],
    [{ longitud: -181 }],
  ])('drops a point with impossible coordinates %j', async (parcial) => {
    expect(await puntos([filaWifi(parcial)])).toEqual([]);
  });

  it('lists the points by id so the ETag only changes when a point changes', async () => {
    const out = await puntos([filaWifi({ codigo: 'b' }), filaWifi({ codigo: 'a' })]);
    expect(out.map((p: { id: string }) => p.id)).toEqual(['a', 'b']);
  });

  it('answers 304 when the phone already has the same points from an older import', async () => {
    let version = IMPORTADO_WIFI;
    const app = appWith({ version: async () => version, filas: async () => [filaWifi()] });
    const etag = (await pedir(app)).res.headers.get('etag') as string;
    version = new Date('2026-12-01T07:00:00Z');
    const again = await pedir(app, { 'If-None-Match': etag });
    expect(again.res.status).toBe(304);
    expect(again.crudo.length).toBe(0);
  });

  it('answers 503 when nothing has been imported yet', async () => {
    const { res, crudo } = await pedir(appWith(sinWifi));
    expect(res.status).toBe(503);
    expect(JSON.parse(crudo.toString('utf8'))).toEqual({ error: 'wifi_unavailable' });
  });

  it('answers 503 when the database fails', async () => {
    const roto: WifiDeps = {
      version: async () => IMPORTADO_WIFI,
      filas: async () => {
        throw new Error('db down');
      },
    };
    expect((await pedir(appWith(roto))).res.status).toBe(503);
  });
});
