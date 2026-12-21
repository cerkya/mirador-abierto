import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createPreciosDeps } from '../../db/precios.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_precios_test');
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
  precios: createPreciosDeps(db),
  wifi: sinWifi,
  activas: sinActivas,
});

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_precios_test with (force)');
  await admin.unsafe('create database mirador_precios_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/precios against Postgres', () => {
  it('returns an empty list before the first import', async () => {
    const res = await app.request('/v1/precios');
    expect(await res.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
  });

  it('serves only the latest Corabastos bulletin, with numbers and missing libras as null', async () => {
    await sql`
      insert into market_prices (source_id, fecha, producto, presentacion, cantidad,
        precio_extra, precio_primera, variacion, kilos, libra_extra, libra_primera)
      values
        ('corabastos-boletin', '2026-11-26', 'TOMATE MILANO', 'KILO', 1, 5000, 4500, 'sube', 1, 2500, 2250),
        ('corabastos-boletin', '2026-11-27', 'TOMATE MILANO', 'KILO', 1, 4500, 4000, 'baja', 1, 2250, 2000),
        ('corabastos-boletin', '2026-11-27', 'HUEVO ROJO AA', '30 UNIDADES', 1, 15000, 15000, 'estable', null, null, null),
        ('otra-fuente', '2026-11-28', 'PAPA', 'KILO', 1, 1, 1, 'estable', 1, 1, 1)`;

    const res = await app.request('/v1/precios');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fecha: '2026-11-27',
      fuente: 'corabastos-boletin',
      items: [
        {
          producto: 'HUEVO ROJO AA',
          presentacion: '30 UNIDADES',
          cantidad: 1,
          precioExtra: 15000,
          precioPrimera: 15000,
          libraExtra: null,
          libraPrimera: null,
          variacion: 'estable',
          historia: [],
        },
        {
          producto: 'TOMATE MILANO',
          presentacion: 'KILO',
          cantidad: 1,
          precioExtra: 4500,
          precioPrimera: 4000,
          libraExtra: 2250,
          libraPrimera: 2000,
          variacion: 'baja',
          historia: [{ fecha: '2026-11-27', libraPrimera: 2000 }],
        },
      ],
    });
  });

  it('reads the bulletin of a given day for the share page, and nothing for a day without one', async () => {
    const deps = createPreciosDeps(db);

    const dia = await deps.boletin('2026-11-26');
    expect(dia).toEqual({
      fecha: '2026-11-26',
      fuente: 'corabastos-boletin',
      items: [
        {
          producto: 'TOMATE MILANO',
          presentacion: 'KILO',
          cantidad: 1,
          precioExtra: 5000,
          precioPrimera: 4500,
          libraExtra: 2500,
          libraPrimera: 2250,
          variacion: 'sube',
        },
      ],
    });
    expect(await deps.boletin('2026-11-28')).toBeNull();

    const res = await app.request('/ver/precios/2026-11-26');
    expect(res.status).toBe(200);
    expect(await res.text()).toContain('26 de noviembre de 2026');
  });

  it('adds one libraPrimera point per ISO week, oldest first, matched on producto, presentacion and cantidad', async () => {
    await sql`delete from market_prices`;
    await sql`
      insert into market_prices (source_id, fecha, producto, presentacion, cantidad,
        precio_extra, precio_primera, variacion, kilos, libra_extra, libra_primera)
      values
        ('corabastos-boletin', '2026-08-03', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 900),
        ('corabastos-boletin', '2026-09-01', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 1000),
        ('corabastos-boletin', '2026-09-08', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 1100),
        ('corabastos-boletin', '2026-11-16', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 1500),
        ('corabastos-boletin', '2026-11-18', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 1600),
        ('corabastos-boletin', '2026-11-18', 'TOMATE MILANO', 'BULTO', 50, 1, 1, 'estable', 50, 1, 7),
        ('corabastos-boletin', '2026-11-26', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 1800),
        ('corabastos-boletin', '2026-11-27', 'TOMATE MILANO', 'KILO', 1, 1, 1, 'estable', 1, 1, 2000),
        ('corabastos-boletin', '2026-11-27', 'HUEVO ROJO AA', '30 UNIDADES', 1, 1, 1, 'estable', null, null, null),
        ('corabastos-boletin', '2026-11-27', 'PAPA', 'KILO', 1, 1, 1, 'estable', 1, 1, 700)`;

    const res = await app.request('/v1/precios');
    const { items } = (await res.json()) as {
      items: { producto: string; presentacion: string; historia: unknown }[];
    };
    const por = (producto: string) => items.find((i) => i.producto === producto)?.historia;
    expect(por('TOMATE MILANO')).toEqual([
      { fecha: '2026-09-08', libraPrimera: 1100 },
      { fecha: '2026-11-18', libraPrimera: 1600 },
      { fecha: '2026-11-27', libraPrimera: 2000 },
    ]);
    expect(por('HUEVO ROJO AA')).toEqual([]);
    expect(por('PAPA')).toEqual([{ fecha: '2026-11-27', libraPrimera: 700 }]);
  });

  it('gives the share page bulletin no history', async () => {
    const dia = await createPreciosDeps(db).boletin('2026-11-27');
    expect(dia?.items[0]).not.toHaveProperty('historia');
  });
});
