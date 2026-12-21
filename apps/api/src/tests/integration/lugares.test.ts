import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createLugaresDeps } from '../../db/lugares.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_lugares_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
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
  lugares: createLugaresDeps(db),
});

const FUENTE = 'osm-lugares-bogota';

async function corrida(source: string, finishedAt: string, status = 'ok') {
  await sql`
    insert into import_runs (source_id, status, finished_at, row_count)
    values (${source}, ${status}, ${finishedAt}, 1)`;
}

async function sitio(
  codigo: string,
  nombre: string,
  radio: number | null = null,
  alias: string[] = [],
) {
  await sql`
    insert into lugares (codigo, nombre, tipo, latitud, longitud, radio, alias)
    values (${codigo}, ${nombre}, 'universidad', 4.6378264, -74.0847239, ${radio}, ${alias})`;
}

async function pedir(headers: Record<string, string> = {}) {
  const res = await app.request('/v1/lugares', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_lugares_test with (force)');
  await admin.unsafe('create database mirador_lugares_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from import_runs`;
  await sql`delete from lugares`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/lugares with Postgres', () => {
  it('answers 503 until the places import has succeeded once', async () => {
    await sitio('osm-r10307846', 'Universidad Nacional de Colombia');
    await corrida(FUENTE, '2026-12-13T08:30:00Z', 'failed');
    await corrida('transmilenio-paraderos-zonales', '2026-12-13T07:00:00Z');
    const res = await app.request('/v1/lugares');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'lugares_unavailable' });
  });

  it('serves every sitio dated by the newest successful places import', async () => {
    await sitio('osm-r10307846', 'Universidad Nacional de Colombia', 600, ['la nacho', 'unal']);
    await sitio('osm-n1', 'Universidad Javeriana');
    await corrida(FUENTE, '2026-12-06T08:30:00Z');
    await corrida(FUENTE, '2026-12-13T08:30:00Z');
    await corrida(FUENTE, '2026-12-20T08:30:00Z', 'failed');
    await corrida('bogota-zonas-wifi', '2026-12-21T07:00:00Z');
    const { res, json } = await pedir();
    expect(res.status).toBe(200);
    expect(json).toEqual({
      generado: '2026-12-13T08:30:00.000Z',
      lugares: [
        {
          id: 'osm-n1',
          nombre: 'Universidad Javeriana',
          tipo: 'universidad',
          lat: 4.637826,
          lon: -74.084724,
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
    const again = await pedir({ 'If-None-Match': res.headers.get('etag') as string });
    expect(again.res.status).toBe(304);
  });
});

describe('migration 0020', () => {
  it('rolls back cleanly and applies again', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0020_down.sql', 'utf8'));
    const [antes] = await sql`select to_regclass('lugares') is not null as exists`;
    expect(antes.exists).toBe(false);
    await sql.unsafe(readFileSync('drizzle/0020_lugares.sql', 'utf8'));
    await sql`
      insert into lugares (codigo, nombre, tipo, latitud, longitud)
      values ('osm-n1', 'Chapinero', 'barrio', 4.6, -74.1)`;
    expect(await sql`select radio, alias from lugares`).toEqual([{ radio: null, alias: [] }]);
  });
});
