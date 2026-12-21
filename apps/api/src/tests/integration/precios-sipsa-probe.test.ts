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

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_sipsa_probe_test');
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
const deps = createPreciosDeps(db);

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_sipsa_probe_test with (force)');
  await admin.unsafe('create database mirador_sipsa_probe_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
  await sql`
    insert into sipsa_prices (fecha, fuente_id, fuente, municipio_id, municipio, departamento,
      grupo, articulo, minimo_kg, maximo_kg, promedio_kg)
    values ('2026-12-07', 11, 'Cali, Probe', '76001', 'CALI', 'VALLE DEL CAUCA',
      'FRUTAS', 'Piña Gold', 0.5, 9.99, 5.25)`;
});

afterAll(async () => {
  await sql.end();
});

describe('SIPSA probe', () => {
  it('decimal min/max/promedio all arrive as JSON numbers on the wire', async () => {
    const res = await app.request('/v1/precios/sipsa?municipio=76001');
    expect(res.status).toBe(200);
    const text = await res.text();
    expect(text).toContain('"minimoKg":0.5');
    expect(text).toContain('"maximoKg":9.99');
    expect(text).toContain('"promedioKg":5.25');
    expect(text).not.toContain('"minimoKg":"');
  });

  it('the sipsa_prices schema rejects null kg columns', async () => {
    await expect(
      sql`
        insert into sipsa_prices (fecha, fuente_id, fuente, municipio_id, municipio, departamento,
          grupo, articulo, minimo_kg, maximo_kg, promedio_kg)
        values ('2026-12-08', 12, 'Cali, Probe 2', '76001', 'CALI', 'VALLE DEL CAUCA',
          'FRUTAS', 'Limón', null, null, 1)`,
    ).rejects.toThrow(/not-null constraint/);
  });

  it('a quote-laden municipio at the deps layer is parameterized, returns null not every town', async () => {
    const inyectado = "76001' OR '1'='1";
    expect(await deps.sipsa(inyectado)).toBeNull();
    expect(await deps.mercadosSipsa()).toEqual([
      {
        municipioId: '76001',
        municipio: 'CALI',
        departamento: 'VALLE DEL CAUCA',
        fuenteId: 11,
        fuente: 'Cali, Probe',
        fecha: '2026-12-07',
      },
    ]);
  });

  it('a syntactically valid DIVIPOLA with no data answers 404 sin_mercado', async () => {
    const res = await app.request('/v1/precios/sipsa?municipio=00000');
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'sin_mercado' });
  });

  it.each([
    ['space inside', '?municipio=0500%201'],
    ['plus sign', '?municipio=0500+1'],
    ['unicode digits', '?municipio=%EF%BC%90%EF%BC%95%EF%BC%90%EF%BC%90%EF%BC%91'],
  ])('R3: %s fails the five-digit check', async (_caso, query) => {
    const res = await app.request(`/v1/precios/sipsa${query}`);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'municipio_invalido' });
  });

  it('/v1/precios?fecha= still answers the Corabastos bulletin shape', async () => {
    const res = await app.request('/v1/precios?fecha=2026-12-01');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
  });
});
