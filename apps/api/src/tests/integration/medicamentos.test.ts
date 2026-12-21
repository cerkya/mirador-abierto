import { gunzipSync } from 'node:zlib';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createMedicamentosDeps } from '../../db/medicamentos.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_medicamentos_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
  version: 't',
  checkDb: async () => true,
  latestRuns: async () => new Map(),
  aire: sinAire,
  clinicas: sinClinicas,
  empresas: sinEmpresas,
  medicamentos: createMedicamentosDeps(db),
  obras: sinObras,
  paraderos: sinParaderos,
  plata: sinPlata,
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
});

type Cum = {
  id: string;
  registro?: string;
  producto?: string;
  estadoregistro?: string;
  vence?: string | null;
  cum?: string;
  estadocum?: string;
  descripcion?: string;
  principio?: string | null;
  forma?: string;
  via?: string;
};

async function cum(filas: Cum[]) {
  for (const f of filas) {
    await sql`
      insert into invima_cum (socrata_id, expediente, producto, titular, registrosanitario,
        fechavencimiento, estadoregistro, estadocum, descripcioncomercial, principioactivo,
        formafarmaceutica, viaadministracion)
      values (${f.id}, '1', ${f.producto ?? 'RYTMONORM'}, 'LAFRANCOL', ${f.registro ?? 'INVIMA 2015M-004879-R3'},
        ${f.vence === undefined ? '09/17/2030' : f.vence}, ${f.estadoregistro ?? 'Vigente'},
        ${f.estadocum ?? 'Activo'}, ${f.descripcion ?? 'CAJA X 10'},
        ${f.principio === undefined ? 'PROPAFENONA' : f.principio},
        ${f.forma ?? 'TABLETA'}, ${f.via ?? 'ORAL'})`;
  }
}

async function corrida(finishedAt: string, status = 'ok', source = 'invima-cum-i7cb-raxc') {
  await sql`
    insert into import_runs (source_id, status, finished_at, row_count)
    values (${source}, ${status}, ${finishedAt}, 1)`;
}

async function catalogo(headers: Record<string, string> = {}) {
  const res = await app.request('/v1/medicamentos/catalogo', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    crudo,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_medicamentos_test with (force)');
  await admin.unsafe('create database mirador_medicamentos_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/medicamentos/catalogo with Postgres', () => {
  it('answers 503 before any successful INVIMA import', async () => {
    await corrida('2026-11-28T05:00:00Z', 'failed');
    await corrida('2026-11-28T05:00:00Z', 'ok', 'rues-c82u-588k');
    await corrida('2026-11-28T05:00:00Z', 'ok', 'invima-cum-vencidos-vwwf-4ftk');
    const { res } = await catalogo();
    expect(res.status).toBe(503);
  });

  it('groups the CUM rows of a registro into one item', async () => {
    await corrida('2026-11-29T05:00:00Z');
    await cum([
      { id: 'a1', descripcion: 'CAJA X 10', principio: 'PROPAFENONA CLORHIDRATO' },
      { id: 'a2', descripcion: 'CAJA X 10', principio: 'OTRO ACTIVO' },
      { id: 'a3', descripcion: 'CAJA X 20', estadocum: 'Inactivo' },
      { id: 'a4', descripcion: 'CAJA X 30', principio: null },
      {
        id: 'b1',
        registro: 'INVIMA 2022M-0016115-R1',
        producto: 'OTRA',
        vence: '01/01/3000',
        estadocum: 'Inactivo',
      },
      { id: 'c1', registro: 'INVIMA 2020M-0000001', estadoregistro: 'Vencido', vence: null },
    ]);
    const { res, json } = await catalogo();
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(json.generado).toBe('2026-11-29T05:00:00.000Z');
    expect(json.items).toEqual([
      {
        registro: 'INVIMA 2015M-004879-R3',
        producto: 'RYTMONORM',
        titular: 'LAFRANCOL',
        estado: 'vigente',
        vence: '2030-09-17',
        principios: ['OTRO ACTIVO', 'PROPAFENONA', 'PROPAFENONA CLORHIDRATO'],
        forma: 'TABLETA',
        via: 'ORAL',
        presentaciones: ['CAJA X 10', 'CAJA X 30'],
      },
      {
        registro: 'INVIMA 2020M-0000001',
        producto: 'RYTMONORM',
        titular: 'LAFRANCOL',
        estado: 'vencido',
        vence: null,
        principios: ['PROPAFENONA'],
        forma: 'TABLETA',
        via: 'ORAL',
        presentaciones: ['CAJA X 10'],
      },
      {
        registro: 'INVIMA 2022M-0016115-R1',
        producto: 'OTRA',
        titular: 'LAFRANCOL',
        estado: 'vigente',
        vence: null,
        principios: ['PROPAFENONA'],
        forma: 'TABLETA',
        via: 'ORAL',
        presentaciones: [],
      },
    ]);
  });

  it('keeps the ETag until a newer import finishes, then rebuilds', async () => {
    const first = await catalogo();
    const etag = first.res.headers.get('etag') as string;
    expect((await catalogo({ 'If-None-Match': etag })).res.status).toBe(304);
    await cum([{ id: 'd1', registro: 'INVIMA 2024M-0000002', producto: 'NUEVA' }]);
    expect((await catalogo({ 'If-None-Match': etag })).res.status).toBe(304);
    await corrida('2026-11-30T05:00:00Z');
    const after = await catalogo({ 'If-None-Match': etag });
    expect(after.res.status).toBe(200);
    expect(after.res.headers.get('etag')).not.toBe(etag);
    expect(after.json.items.map((i: { registro: string }) => i.registro)).toContain(
      'INVIMA 2024M-0000002',
    );
  });
});

async function vencidos(filas: Cum[]) {
  for (const f of filas) {
    await sql`
      insert into invima_cum_vencidos (socrata_id, expediente, producto, titular, registrosanitario,
        fechavencimiento, estadoregistro, estadocum, descripcioncomercial, principioactivo,
        formafarmaceutica, viaadministracion)
      values (${f.id}, '20021168', ${f.producto ?? 'ACICLOVIR800 MG TABLE TAS'},
        'LABORATORIOSRICHMOND COLOMBIA S.A.S.', ${f.registro ?? 'INVIMA 2011M-0012292'},
        ${f.vence === undefined ? '2016-07-12T00:00:00.000' : f.vence},
        ${f.estadoregistro ?? 'Vencido'}, ${f.estadocum ?? 'Inactivo'},
        ${f.descripcion ?? 'CAJA X 20 TABLETAS'},
        ${f.principio === undefined ? 'ACICLOVIR' : f.principio},
        ${f.forma ?? 'TABLETA'}, ${f.via ?? 'ORAL'})`;
  }
}

describe('expired registros from INVIMA vwwf-4ftk', () => {
  it('lists a registro found only among the expired as vencido', async () => {
    await vencidos([{ id: 'v1' }]);
    await corrida('2026-12-01T05:00:00Z', 'ok', 'invima-cum-vencidos-vwwf-4ftk');
    const { res, json } = await catalogo();
    expect(res.status).toBe(200);
    expect(json.generado).toBe('2026-12-01T05:00:00.000Z');
    expect(
      json.items.find((i: { registro: string }) => i.registro === 'INVIMA 2011M-0012292'),
    ).toEqual({
      registro: 'INVIMA 2011M-0012292',
      producto: 'ACICLOVIR800 MG TABLE TAS',
      titular: 'LABORATORIOSRICHMOND COLOMBIA S.A.S.',
      estado: 'vencido',
      vence: '2016-07-12',
      principios: ['ACICLOVIR'],
      forma: 'TABLETA',
      via: 'ORAL',
      presentaciones: [],
    });
  });

  it('keeps the current CUM row when a registro is in both datasets', async () => {
    await vencidos([{ id: 'v2', registro: 'INVIMA 2015M-004879-R3', producto: 'VIEJO' }]);
    await corrida('2026-12-02T05:00:00Z', 'ok', 'invima-cum-vencidos-vwwf-4ftk');
    const { json } = await catalogo();
    const items = json.items.filter(
      (i: { registro: string }) => i.registro === 'INVIMA 2015M-004879-R3',
    );
    expect(items).toHaveLength(1);
    expect(items[0]).toMatchObject({ producto: 'RYTMONORM', estado: 'vigente' });
  });
});
