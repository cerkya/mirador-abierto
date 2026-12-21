import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createWifiDeps } from '../../db/wifi.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_wifi_test');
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
  wifi: createWifiDeps(db),
  activas: sinActivas,
});

const FUENTE = 'bogota-zonas-wifi';

async function corrida(source: string, finishedAt: string, status = 'ok') {
  await sql`
    insert into import_runs (source_id, status, finished_at, row_count)
    values (${source}, ${status}, ${finishedAt}, 1)`;
}

async function punto(
  codigo: string,
  nombre: string,
  direccion: string | null,
  fuente = FUENTE,
  latitud = 4.65812345,
  longitud = -74.07198765,
) {
  await sql`
    insert into zonas_wifi (codigo, nombre, direccion, latitud, longitud, fuente)
    values (${codigo}, ${nombre}, ${direccion}, ${latitud}, ${longitud}, ${fuente})`;
}

const BOGOTA = 'Secretaría General de la Alcaldía Mayor de Bogotá';

async function pedir(headers: Record<string, string> = {}) {
  const res = await app.request('/v1/wifi', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  return {
    res,
    json: res.status === 200 ? JSON.parse(gunzipSync(crudo).toString('utf8')) : null,
  };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_wifi_test with (force)');
  await admin.unsafe('create database mirador_wifi_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from import_runs`;
  await sql`delete from zonas_wifi`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/wifi with Postgres', () => {
  it('answers 503 until the wifi import has succeeded once', async () => {
    await punto('41', 'Parque de los Novios', null);
    await corrida(FUENTE, '2026-11-29T07:00:00Z', 'failed');
    await corrida('transmilenio-paraderos-zonales', '2026-11-29T07:00:00Z');
    expect((await pedir()).res.status).toBe(503);
  });

  it('serves every point dated by the newest successful wifi import', async () => {
    await punto('41', 'Parque de los Novios', 'Calle 63 # 45-10');
    await punto('7', 'Biblioteca Virgilio Barco', null);
    await corrida(FUENTE, '2026-11-28T07:00:00Z');
    await corrida(FUENTE, '2026-11-29T07:00:00Z');
    await corrida(FUENTE, '2026-11-30T07:00:00Z', 'failed');
    const { res, json } = await pedir();
    expect(res.status).toBe(200);
    expect(json).toEqual({
      generado: '2026-11-29T07:00:00.000Z',
      puntos: [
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
      ],
    });
  });

  it('serves every wifi source and dates the file by the newest import of any of them', async () => {
    await punto('41', 'Parque de los Novios', null);
    await punto('pereira:row-1', 'ALTAGRACIA', null, 'pereira-zonas-wifi', 4.740152, -75.712668);
    await punto('otra:1', 'No es wifi', null, 'otra-fuente', 4.6, -74.1);
    await corrida(FUENTE, '2026-11-29T07:00:00Z');
    await corrida('pereira-zonas-wifi', '2026-12-02T07:00:00Z');
    await corrida('cali-zonas-wifi', '2026-12-03T07:00:00Z', 'failed');
    await corrida('transmilenio-paraderos-zonales', '2026-12-04T07:00:00Z');
    const { res, json } = await pedir();
    expect(res.status).toBe(200);
    expect(json.generado).toBe('2026-12-02T07:00:00.000Z');
    expect(json.puntos.map((p: { id: string; fuente: string }) => [p.id, p.fuente])).toEqual([
      ['41', BOGOTA],
      ['pereira:row-1', 'Alcaldía de Pereira'],
    ]);
  });

  it('answers 200 once any wifi source has imported, even before Bogotá', async () => {
    await punto('cali:001', 'Parque Ingenio', null, 'cali-zonas-wifi', 3.38625, -76.52961);
    await corrida('cali-zonas-wifi', '2026-12-01T07:00:00Z');
    const { res, json } = await pedir();
    expect(res.status).toBe(200);
    expect(json.puntos.map((p: { id: string }) => p.id)).toEqual(['cali:001']);
  });
});

describe('migration 0018', () => {
  it('credits existing rows to Bogotá, then requires a source on every new row', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0018_down.sql', 'utf8'));
    await sql`
      insert into zonas_wifi (codigo, nombre, latitud, longitud)
      values ('41', 'Parque de los Novios', 4.6, -74.1)`;
    await sql.unsafe(readFileSync('drizzle/0018_zonas_wifi_fuente.sql', 'utf8'));
    expect(await sql`select codigo, fuente from zonas_wifi`).toEqual([
      { codigo: '41', fuente: FUENTE },
    ]);
    await expect(
      sql`insert into zonas_wifi (codigo, nombre, latitud, longitud) values ('7', 'x', 4.6, -74.1)`,
    ).rejects.toThrow(/fuente/);
  });

  it('rolls back to Bogotá rows only and applies again', async () => {
    await punto('41', 'Parque de los Novios', null);
    await punto('pereira:row-1', 'ALTAGRACIA', null, 'pereira-zonas-wifi');
    await sql.unsafe(readFileSync('drizzle/rollback/0018_down.sql', 'utf8'));
    const columnas = await sql`
      select column_name from information_schema.columns
      where table_name = 'zonas_wifi' and column_name = 'fuente'`;
    expect(columnas).toHaveLength(0);
    expect(await sql`select codigo from zonas_wifi`).toEqual([{ codigo: '41' }]);
    await sql.unsafe(readFileSync('drizzle/0018_zonas_wifi_fuente.sql', 'utf8'));
    expect(await sql`select codigo, fuente from zonas_wifi`).toEqual([
      { codigo: '41', fuente: FUENTE },
    ]);
  });
});

describe('migration 0015', () => {
  it('rolls back cleanly and applies again', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0015_down.sql', 'utf8'));
    const [antes] = await sql`select to_regclass('zonas_wifi') is not null as exists`;
    expect(antes.exists).toBe(false);
    await sql.unsafe(readFileSync('drizzle/0015_zonas_wifi.sql', 'utf8'));
    const [despues] = await sql`select to_regclass('zonas_wifi') is not null as exists`;
    expect(despues.exists).toBe(true);
    await sql.unsafe(readFileSync('drizzle/0018_zonas_wifi_fuente.sql', 'utf8'));
  });
});
