import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createCiclorrutasDeps } from '../../db/ciclorrutas.js';
import { createDb } from '../../db/client.js';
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

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_ciclorrutas_test');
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
  ciclorrutas: createCiclorrutasDeps(db),
});

const FUENTE = 'bogota-red-biciusuarios';
const RUTA = '/v1/ciclorrutas';

async function corrida(source: string, finishedAt: string, status = 'ok') {
  await sql`
    insert into import_runs (source_id, status, finished_at, row_count)
    values (${source}, ${status}, ${finishedAt}, 1)`;
}

async function linea(codigo: string, coordenadas: number[][]) {
  await sql`insert into ciclorrutas (codigo, coordenadas) values (${codigo}, ${JSON.stringify(coordenadas)}::jsonb)`;
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_ciclorrutas_test with (force)');
  await admin.unsafe('create database mirador_ciclorrutas_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from import_runs`;
  await sql`delete from ciclorrutas`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/ciclorrutas with Postgres', () => {
  it('answers 503 until the lanes import has succeeded once', async () => {
    await linea('1', [
      [-74.06, 4.61],
      [-74.059, 4.612],
    ]);
    await corrida(FUENTE, '2026-12-14T07:00:00Z', 'failed');
    const res = await app.request(RUTA);
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'ciclorrutas_unavailable' });
  });

  it('serves every stored lane dated by the newest successful import', async () => {
    await linea('1', [
      [-74.06, 4.61],
      [-74.059, 4.612],
    ]);
    await linea('2', [
      [-74.1, 4.7],
      [-74.09, 4.71],
    ]);
    await corrida(FUENTE, '2026-12-13T07:00:00Z');
    await corrida(FUENTE, '2026-12-14T07:00:00Z');
    const res = await app.request(RUTA);
    expect(res.status).toBe(200);
    const json = JSON.parse(gunzipSync(Buffer.from(await res.arrayBuffer())).toString('utf8'));
    expect(json.generado).toBe('2026-12-14T07:00:00.000Z');
    expect(json.ciclorrutas).toEqual([
      {
        id: '1',
        coordenadas: [
          [-74.06, 4.61],
          [-74.059, 4.612],
        ],
      },
      {
        id: '2',
        coordenadas: [
          [-74.1, 4.7],
          [-74.09, 4.71],
        ],
      },
    ]);
    const again = await app.request(RUTA, {
      headers: { 'If-None-Match': res.headers.get('etag') as string },
    });
    expect(again.status).toBe(304);
  });
});

describe('migration 0021', () => {
  it('rolls back cleanly and applies again', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0021_down.sql', 'utf8'));
    const [antes] = await sql`select to_regclass('ciclorrutas') is not null as exists`;
    expect(antes.exists).toBe(false);
    await sql.unsafe(readFileSync('drizzle/0021_ciclorrutas.sql', 'utf8'));
    await linea('1', [
      [-74.06, 4.61],
      [-74.059, 4.612],
    ]);
    expect(await sql`select codigo from ciclorrutas`).toEqual([{ codigo: '1' }]);
  });
});
