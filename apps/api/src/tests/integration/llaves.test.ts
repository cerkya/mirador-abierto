import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { crearLlave, createLlavesDeps, revocarLlave, usoPorDia } from '../../db/llaves.js';
import { hashLlave } from '../../llaves/llave.js';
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

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_llaves_test');
const { db, sql } = createDb(testUrl);
const reloj = { ahora: new Date('2026-11-30T12:00:00Z') };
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
  llaves: createLlavesDeps(db),
  now: () => reloj.ahora,
});

const bearer = (llave: string) => ({ headers: { Authorization: `Bearer ${llave}` } });
const nueva = (parcial: Partial<Parameters<typeof crearLlave>[1]> = {}) =>
  crearLlave(db, { proyecto: 'Datos abiertos', correo: 'dev@ejemplo.co', ...parcial });

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_llaves_test with (force)');
  await admin.unsafe('create database mirador_llaves_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from api_keys`;
  reloj.ahora = new Date('2026-11-30T12:00:00Z');
});

afterAll(async () => {
  await sql.end();
});

describe('api_keys with Postgres', () => {
  it('stores the hash, a display prefix and the contact, never the secret', async () => {
    const { id, llave, prefijo } = await nueva({ porMinuto: 5, cuotaDiaria: 50 });
    expect(llave).toMatch(/^mir_live_[A-Za-z0-9_-]{43}$/);
    expect(prefijo).toBe(llave.slice(0, 15));
    const [fila] = await sql`select * from api_keys where id = ${id}`;
    expect(fila).toMatchObject({
      prefix: prefijo,
      project: 'Datos abiertos',
      contact_email: 'dev@ejemplo.co',
      per_minute: 5,
      daily_quota: 50,
      revoked_at: null,
    });
    expect(Buffer.from(fila?.secret_hash)).toEqual(hashLlave(llave));
    const [{ texto }] = await sql`select row_to_json(k)::text as texto from api_keys k`;
    expect(texto).not.toContain(llave.slice(15));
  });

  it('uses 60 per minute and 10,000 per day by default', async () => {
    const { id } = await nueva();
    const [fila] = await sql`select per_minute, daily_quota from api_keys where id = ${id}`;
    expect(fila).toEqual({ per_minute: 60, daily_quota: 10_000 });
  });

  it('refuses a non-positive limit', async () => {
    const restriccion = (p: Promise<unknown>) =>
      p.then(
        () => null,
        (e: { cause?: { constraint_name?: string } }) => e.cause?.constraint_name,
      );
    expect(await restriccion(nueva({ porMinuto: 0 }))).toBe('api_keys_per_minute_check');
    expect(await restriccion(nueva({ cuotaDiaria: -1 }))).toBe('api_keys_daily_quota_check');
    expect(Number((await sql`select count(*) as n from api_keys`)[0]?.n)).toBe(0);
  });

  it('serves a created key and counts requests per key, route and day', async () => {
    const { id, llave, prefijo } = await nueva();
    for (let i = 0; i < 2; i++) {
      expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    }
    await app.request('/v1/empresas/900123456?q=secreto', bearer(llave));
    reloj.ahora = new Date('2026-12-01T00:00:01Z');
    await app.request('/v1/precios', bearer(llave));
    await app.request('/v1/precios');

    expect(await usoPorDia(db, { desde: '2026-11-30', hasta: '2026-12-01' })).toEqual([
      {
        dia: '2026-11-30',
        id,
        prefijo,
        proyecto: 'Datos abiertos',
        ruta: '/v1/empresas/:nit',
        peticiones: 1,
      },
      {
        dia: '2026-11-30',
        id,
        prefijo,
        proyecto: 'Datos abiertos',
        ruta: '/v1/precios',
        peticiones: 2,
      },
      {
        dia: '2026-12-01',
        id,
        prefijo,
        proyecto: 'Datos abiertos',
        ruta: '/v1/precios',
        peticiones: 1,
      },
    ]);
    expect(await usoPorDia(db, { desde: '2026-12-01', hasta: '2026-12-01' })).toHaveLength(1);
    const columnas = await sql`
      select column_name from information_schema.columns where table_name = 'api_key_usage'
      order by column_name`;
    expect(columnas.map((c) => c.column_name)).toEqual(['day', 'endpoint', 'key_id', 'requests']);
    const [{ texto }] = await sql`
      select coalesce(string_agg(row_to_json(u)::text, ''), '') as texto from api_key_usage u`;
    expect(texto).not.toMatch(/900123456|secreto/);
  });

  it('enforces the daily quota atomically under concurrent requests', async () => {
    const { id } = await nueva({ cuotaDiaria: 5 });
    const deps = createLlavesDeps(db);
    const respuestas = await Promise.all(
      Array.from({ length: 20 }, () => deps.contarDia(id, '2026-11-30', 5)),
    );
    expect(respuestas.filter(Boolean)).toHaveLength(5);
    const [{ requests }] = await sql`
      select requests from api_key_days where key_id = ${id} and day = '2026-11-30'`;
    expect(requests).toBe(5);
  });

  it('answers 429 once the stored day is full', async () => {
    const { llave } = await nueva({ cuotaDiaria: 1 });
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(429);
    expect(res.headers.get('Retry-After')).toBe('43200');
  });

  it('revokes a key so it gets 401, and reports an unknown or repeated revoke', async () => {
    const { id, llave } = await nueva();
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    expect(await revocarLlave(db, id)).toBe(true);
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: 'api_key_invalida' });
    expect(await revocarLlave(db, id)).toBe(false);
    expect(await revocarLlave(db, id + 1000)).toBe(false);
    const [{ revoked_at }] = await sql`select revoked_at from api_keys where id = ${id}`;
    expect(revoked_at).not.toBeNull();
  });

  it('removes a key usage when the key row is deleted', async () => {
    const { id, llave } = await nueva();
    await app.request('/v1/precios', bearer(llave));
    await sql`delete from api_keys where id = ${id}`;
    const [{ n }] = await sql`
      select (select count(*) from api_key_usage) + (select count(*) from api_key_days) as n`;
    expect(Number(n)).toBe(0);
  });
});
