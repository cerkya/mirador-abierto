import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createActivasDeps } from '../../db/activas.js';
import { createDb } from '../../db/client.js';
import { ACTIVAS_POR_MINUTO_PREDETERMINADO } from '../../llaves/limites.js';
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

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_activas_test');
const { db, sql } = createDb(testUrl);
const reloj = { ahora: new Date('2026-12-15T12:00:00Z') };
const nuevaApp = () =>
  createApp({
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
    activas: createActivasDeps(db),
    now: () => reloj.ahora,
  });
let app = nuevaApp();

const activa = () => app.request('/v1/activa', { method: 'POST' });
const filas = () => sql`select mes, total from instalaciones_activas_mes order by mes`;

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_activas_test with (force)');
  await admin.unsafe('create database mirador_activas_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from instalaciones_activas_mes`;
  reloj.ahora = new Date('2026-12-15T12:00:00Z');
  app = nuevaApp();
});

afterAll(async () => {
  await sql.end();
});

describe('instalaciones_activas_mes with Postgres', () => {
  it('adds one to the month total on every call', async () => {
    expect((await activa()).status).toBe(204);
    expect((await activa()).status).toBe(204);
    expect(await filas()).toMatchObject([{ mes: '2026-12', total: 2 }]);
  });

  it('keeps one row per month', async () => {
    await activa();
    reloj.ahora = new Date('2027-01-01T04:59:59Z');
    await activa();
    reloj.ahora = new Date('2027-01-01T05:00:00Z');
    await activa();
    expect(await filas()).toMatchObject([
      { mes: '2026-12', total: 2 },
      { mes: '2027-01', total: 1 },
    ]);
  });

  it('counts concurrent calls without losing any', async () => {
    await Promise.all(Array.from({ length: ACTIVAS_POR_MINUTO_PREDETERMINADO }, activa));
    expect(await filas()).toMatchObject([
      { mes: '2026-12', total: ACTIVAS_POR_MINUTO_PREDETERMINADO },
    ]);
  });

  it('stores only the month and the total', async () => {
    await activa();
    const columnas = await sql`
      select column_name from information_schema.columns
      where table_name = 'instalaciones_activas_mes' order by column_name
    `;
    expect(columnas.map((c) => c.column_name)).toEqual(['mes', 'total']);
  });
});
