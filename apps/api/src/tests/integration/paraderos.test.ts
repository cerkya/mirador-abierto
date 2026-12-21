import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createParaderosDeps } from '../../db/paraderos.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_paraderos_test');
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
  paraderos: createParaderosDeps(db),
  plata: sinPlata,
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
});

const ZONALES = 'transmilenio-paraderos-zonales';
const TRONCALES = 'transmilenio-estaciones-troncales';

async function corrida(source: string, finishedAt: string, status = 'ok') {
  await sql`
    insert into import_runs (source_id, status, finished_at, row_count)
    values (${source}, ${status}, ${finishedAt}, 1)`;
}

async function parada(
  tabla: 'paraderos_zonales' | 'estaciones_troncales',
  codigo: string,
  nombre: string,
  direccion: string | null,
  lat: number,
  lon: number,
) {
  await sql`
    insert into ${sql(tabla)} (codigo, nombre, direccion, latitud, longitud)
    values (${codigo}, ${nombre}, ${direccion}, ${lat}, ${lon})`;
}

async function pedir(headers: Record<string, string> = {}) {
  const res = await app.request('/v1/paraderos', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_paraderos_test with (force)');
  await admin.unsafe('create database mirador_paraderos_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from import_runs`;
  await sql`delete from paraderos_zonales`;
  await sql`delete from estaciones_troncales`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/paraderos with Postgres', () => {
  it('answers 503 until both TransMilenio imports have succeeded once', async () => {
    await parada('paraderos_zonales', '005A13', 'Instituto', null, 4.5, -74.1);
    expect((await pedir()).res.status).toBe(503);
    await corrida(ZONALES, '2026-11-29T07:00:00Z');
    await corrida(TRONCALES, '2026-11-29T07:00:00Z', 'failed');
    await corrida('rues-c82u-588k', '2026-11-29T07:00:00Z');
    expect((await pedir()).res.status).toBe(503);
  });

  it('joins stations and stops, troncal first, and dates the file by the older import', async () => {
    await parada(
      'paraderos_zonales',
      '005A13',
      'Instituto Nacional de Cancerología',
      'AC 1 - KR 9',
      4.58880406,
      -74.08405272,
    );
    await parada('paraderos_zonales', '012A00', 'Br. San Bernardo', null, 4.59084747, -74.0872);
    await parada(
      'estaciones_troncales',
      '10000',
      'Portal 20 de Julio',
      'Kra 5 a Cl 33 Sur',
      4.56571811,
      -74.09700839,
    );
    await corrida(ZONALES, '2026-11-29T07:00:00Z');
    await corrida(ZONALES, '2026-11-28T07:00:00Z');
    await corrida(TRONCALES, '2026-11-28T08:00:00Z');
    await corrida(TRONCALES, '2026-11-29T09:00:00Z', 'failed');
    const { res, json } = await pedir();
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(json).toEqual({
      generado: '2026-11-28T08:00:00.000Z',
      paraderos: [
        {
          id: 'troncal-10000',
          nombre: 'Portal 20 de Julio',
          tipo: 'troncal',
          lat: 4.565718,
          lon: -74.097008,
          direccion: 'Kra 5 a Cl 33 Sur',
        },
        {
          id: 'zonal-005A13',
          nombre: 'Instituto Nacional de Cancerología',
          tipo: 'zonal',
          lat: 4.588804,
          lon: -74.084053,
          direccion: 'AC 1 - KR 9',
        },
        {
          id: 'zonal-012A00',
          nombre: 'Br. San Bernardo',
          tipo: 'zonal',
          lat: 4.590847,
          lon: -74.0872,
        },
      ],
    });
  });

  it('rebuilds after a newer import and keeps the ETag when the stops are the same', async () => {
    await parada('paraderos_zonales', '005A13', 'Instituto', null, 4.5, -74.1);
    await parada('estaciones_troncales', '10000', 'Portal', null, 4.6, -74.1);
    await corrida(ZONALES, '2026-11-29T07:00:00Z');
    await corrida(TRONCALES, '2026-11-29T07:00:00Z');
    const first = await pedir();
    const etag = first.res.headers.get('etag') as string;
    expect((await pedir({ 'If-None-Match': etag })).res.status).toBe(304);
    await corrida(ZONALES, '2026-11-30T07:00:00Z');
    await corrida(TRONCALES, '2026-11-30T07:00:00Z');
    const same = await pedir({ 'If-None-Match': etag });
    expect(same.res.status).toBe(304);
    await parada('paraderos_zonales', '006A01', 'Nuevo', null, 4.5, -74.2);
    await corrida(ZONALES, '2026-12-01T07:00:00Z');
    await corrida(TRONCALES, '2026-12-01T07:00:00Z');
    const after = await pedir({ 'If-None-Match': etag });
    expect(after.res.status).toBe(200);
    expect(after.json.paraderos.map((p: { id: string }) => p.id)).toContain('zonal-006A01');
  });
});

describe('migration 0010', () => {
  it('rolls back cleanly', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0010_down.sql', 'utf8'));
    for (const tabla of ['paraderos_zonales', 'estaciones_troncales']) {
      const [{ exists }] = await sql`select to_regclass(${tabla}) is not null as exists`;
      expect(exists).toBe(false);
    }
    await sql.unsafe(
      readFileSync('drizzle/0010_paraderos.sql', 'utf8').replaceAll('--> statement-breakpoint', ''),
    );
    const [{ exists }] = await sql`select to_regclass('paraderos_zonales') is not null as exists`;
    expect(exists).toBe(true);
  });
});
