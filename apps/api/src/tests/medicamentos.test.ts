import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { MedicamentosDeps } from '../medicamentos/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { conFilas, fila, IMPORTADO, sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(medicamentos: MedicamentosDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
  });
}

async function catalogo(medicamentos: MedicamentosDeps, headers: Record<string, string> = {}) {
  const res = await appWith(medicamentos).request('/v1/medicamentos/catalogo', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return { res, crudo };
}

async function items(filas: ReturnType<typeof fila>[]) {
  const { crudo } = await catalogo(conFilas(filas));
  return JSON.parse(gunzipSync(crudo).toString('utf8')).items;
}

describe('GET /v1/medicamentos/catalogo', () => {
  it('answers gzip JSON with generado and one item with every contract field', async () => {
    const { res, crudo } = await catalogo(
      conFilas([fila({ vencimientos: ['09/17/2030'], principios: ['B', 'A'] })]),
    );
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(JSON.parse(gunzipSync(crudo).toString('utf8'))).toEqual({
      generado: IMPORTADO.toISOString(),
      items: [
        {
          registro: 'INVIMA 2015M-004879-R3',
          producto: 'RYTMONORM® 300 MG TABLETAS',
          titular: 'LABORATORIOS FRANCO COLOMBIANO LAFRANCOL S.A.S',
          estado: 'vigente',
          vence: '2030-09-17',
          principios: ['A', 'B'],
          forma: 'TABLETA CUBIERTA (GRAGEA)',
          via: 'ORAL',
          presentaciones: ['CAJA POR 10 TABLETAS EN BLISTER.'],
        },
      ],
    });
  });

  it('keeps one item per registro, in registro order', async () => {
    const out = await items([
      fila({ registro: 'INVIMA 2022M-0016115-R1' }),
      fila({ registro: 'INVIMA 2015M-004879-R3' }),
    ]);
    expect(out.map((i: { registro: string }) => i.registro)).toEqual([
      'INVIMA 2015M-004879-R3',
      'INVIMA 2022M-0016115-R1',
    ]);
  });

  it.each([
    ['Vigente', 'vigente'],
    ['vigente ', 'vigente'],
    ['Vencido', 'vencido'],
    ['VENCIDO', 'vencido'],
    ['En trámite de renovación', 'otro'],
    ['Cancelado', 'otro'],
    ['', 'otro'],
    [null, 'otro'],
  ])('maps estadoregistro %j to %s', async (origen, estado) => {
    const [item] = await items([fila({ estadoregistro: origen })]);
    expect(item.estado).toBe(estado);
  });

  it.each([
    [['09/17/2030'], '2030-09-17'],
    [['01/01/3000'], null],
    [['12/31/3000'], null],
    [[], null],
    [['', 'basura', '13/45/2030'], null],
    [['01/01/3000', '04/01/2030'], '2030-04-01'],
    [['04/01/2030', '11/12/2031'], '2031-11-12'],
    [['2030-04-01T00:00:00.000'], '2030-04-01'],
  ])('formats vence from %j as %j', async (vencimientos, vence) => {
    const [item] = await items([fila({ vencimientos })]);
    expect(item.vence).toBe(vence);
  });

  it('lists the presentaciones given, trimmed, without blanks or duplicates', async () => {
    const [item] = await items([
      fila({ presentaciones: [' CAJA X 10 ', 'CAJA X 10', '', 'FRASCO X 100 ML'] }),
    ]);
    expect(item.presentaciones).toEqual(['CAJA X 10', 'FRASCO X 100 ML']);
  });

  it('keeps an empty presentaciones list when no CUM is active', async () => {
    const [item] = await items([fila({ presentaciones: [] })]);
    expect(item.presentaciones).toEqual([]);
  });

  it('cleans principios and nullable fields', async () => {
    const [item] = await items([
      fila({ principios: ['  X  Y ', 'X Y', ''], forma: ' ', via: null, producto: null }),
    ]);
    expect(item.principios).toEqual(['X Y']);
    expect(item.forma).toBeNull();
    expect(item.via).toBeNull();
    expect(item.producto).toBe('');
  });

  it('sends an ETag and answers 304 with no body on a matching If-None-Match', async () => {
    const deps = conFilas([fila()]);
    const first = await catalogo(deps);
    const etag = first.res.headers.get('etag');
    expect(etag).toMatch(/^"[0-9a-f]{16,}"$/);
    const again = await catalogo(deps, { 'If-None-Match': etag as string });
    expect(again.res.status).toBe(304);
    expect(again.res.headers.get('etag')).toBe(etag);
    expect(again.crudo.length).toBe(0);
  });

  it('accepts a weak or listed ETag and the wildcard', async () => {
    const deps = conFilas([fila()]);
    const etag = (await catalogo(deps)).res.headers.get('etag') as string;
    for (const v of [`W/${etag}`, `"otro", ${etag}`, '*']) {
      expect((await catalogo(deps, { 'If-None-Match': v })).res.status).toBe(304);
    }
  });

  it('answers 200 with the full body for a different If-None-Match', async () => {
    const { res, crudo } = await catalogo(conFilas([fila()]), { 'If-None-Match': '"viejo"' });
    expect(res.status).toBe(200);
    expect(crudo.length).toBeGreaterThan(0);
  });

  it('builds once per import and rebuilds when the import changes', async () => {
    let version = IMPORTADO;
    let construcciones = 0;
    const deps: MedicamentosDeps = {
      version: async () => version,
      filas: async () => {
        construcciones++;
        return [fila({ producto: `P${construcciones}` })];
      },
    };
    const app = appWith(deps);
    const get = async () => {
      const res = await app.request('/v1/medicamentos/catalogo');
      return { etag: res.headers.get('etag'), cuerpo: await res.arrayBuffer() };
    };
    const a = await get();
    const b = await get();
    expect(construcciones).toBe(1);
    expect(b.etag).toBe(a.etag);
    version = new Date('2026-11-30T05:00:00Z');
    const c = await get();
    expect(construcciones).toBe(2);
    expect(c.etag).not.toBe(a.etag);
  });

  it('builds once for concurrent first requests', async () => {
    let construcciones = 0;
    const deps: MedicamentosDeps = {
      version: async () => IMPORTADO,
      filas: async () => {
        construcciones++;
        await new Promise((r) => setTimeout(r, 20));
        return [fila()];
      },
    };
    const app = appWith(deps);
    await Promise.all(Array.from({ length: 5 }, () => app.request('/v1/medicamentos/catalogo')));
    expect(construcciones).toBe(1);
  });

  it('answers 503 medicamentos_unavailable when the database fails', async () => {
    for (const deps of [
      { version: async () => Promise.reject(new Error('db')), filas: async () => [] },
      {
        version: async () => IMPORTADO,
        filas: async () => Promise.reject(new Error('db')),
      },
    ] satisfies MedicamentosDeps[]) {
      const res = await appWith(deps).request('/v1/medicamentos/catalogo');
      expect(res.status).toBe(503);
      expect(await res.json()).toEqual({ error: 'medicamentos_unavailable' });
    }
  });

  it('answers 503 when INVIMA has never been imported', async () => {
    const res = await appWith(sinMedicamentos).request('/v1/medicamentos/catalogo');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'medicamentos_unavailable' });
  });

  it('recovers after a failed build', async () => {
    let falla = true;
    const deps: MedicamentosDeps = {
      version: async () => IMPORTADO,
      filas: async () => (falla ? Promise.reject(new Error('db')) : [fila()]),
    };
    const app = appWith(deps);
    expect((await app.request('/v1/medicamentos/catalogo')).status).toBe(503);
    falla = false;
    expect((await app.request('/v1/medicamentos/catalogo')).status).toBe(200);
  });
});
