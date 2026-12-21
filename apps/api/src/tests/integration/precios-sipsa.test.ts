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

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_precios_sipsa_test');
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

const CAVASA = 'Cali, Cavasa';
const SANTA_HELENA = 'Cali, Santa Helena';
const MEDELLIN = 'Medellín, Central Mayorista de Antioquia';

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_precios_sipsa_test with (force)');
  await admin.unsafe('create database mirador_precios_sipsa_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

afterAll(async () => {
  await sql.end();
});

describe('SIPSA prices against Postgres', () => {
  it('lists no markets before the first import', async () => {
    const res = await app.request('/v1/precios/sipsa/mercados');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fuente: 'dane-sipsa', mercados: [] });
  });

  describe('with two markets in Cali on different days and one in Medellín', () => {
    beforeAll(async () => {
      await sql`
        insert into sipsa_prices (fecha, fuente_id, fuente, municipio_id, municipio, departamento,
          grupo, articulo, minimo_kg, maximo_kg, promedio_kg)
        values
          ('2026-12-05', 79, ${SANTA_HELENA}, '76001', 'CALI', 'VALLE DEL CAUCA', 'FRUTAS', 'Mango Tommy', 1, 2, 1.5),
          ('2026-12-04', 79, ${SANTA_HELENA}, '76001', 'CALI', 'VALLE DEL CAUCA', 'FRUTAS', 'Banano', 9, 9, 9),
          ('2026-12-07', 80, ${CAVASA}, '76001', 'CALI', 'VALLE DEL CAUCA', 'VERDURAS Y HORTALIZAS', 'Zanahoria', 1000, 1400, 1200.5),
          ('2026-12-07', 80, ${CAVASA}, '76001', 'CALI', 'VALLE DEL CAUCA', 'VERDURAS Y HORTALIZAS', 'Cebolla junca', 800, 1100, 950),
          ('2026-12-06', 80, ${CAVASA}, '76001', 'CALI', 'VALLE DEL CAUCA', 'VERDURAS Y HORTALIZAS', 'Arveja verde', 5, 5, 5),
          ('2026-12-07', 56, ${MEDELLIN}, '05001', 'MEDELLÍN', 'ANTIOQUIA', 'VERDURAS Y HORTALIZAS', 'Cebolla junca', 1200, 1500, 1350),
          ('2026-12-03', 56, ${MEDELLIN}, '05001', 'MEDELLÍN', 'ANTIOQUIA', 'VERDURAS Y HORTALIZAS', 'Papa criolla', 7, 7, 7)`;
    });

    it('lists one entry per market on its own latest day, by town then market', async () => {
      const res = await app.request('/v1/precios/sipsa/mercados');
      expect(res.status).toBe(200);
      expect(await res.json()).toEqual({
        fuente: 'dane-sipsa',
        mercados: [
          {
            municipioId: '76001',
            municipio: 'CALI',
            departamento: 'VALLE DEL CAUCA',
            fuenteId: 80,
            fuente: CAVASA,
            fecha: '2026-12-07',
          },
          {
            municipioId: '76001',
            municipio: 'CALI',
            departamento: 'VALLE DEL CAUCA',
            fuenteId: 79,
            fuente: SANTA_HELENA,
            fecha: '2026-12-05',
          },
          {
            municipioId: '05001',
            municipio: 'MEDELLÍN',
            departamento: 'ANTIOQUIA',
            fuenteId: 56,
            fuente: MEDELLIN,
            fecha: '2026-12-07',
          },
        ],
      });
    });

    it("serves each of the town's markets on its own latest day, items by articulo, numbers as numbers", async () => {
      const res = await app.request('/v1/precios/sipsa?municipio=76001');
      expect(res.status).toBe(200);
      expect(await res.json()).toEqual({
        fuente: 'dane-sipsa',
        municipioId: '76001',
        municipio: 'CALI',
        departamento: 'VALLE DEL CAUCA',
        mercados: [
          {
            fuenteId: 80,
            fuente: CAVASA,
            fecha: '2026-12-07',
            items: [
              {
                articulo: 'Cebolla junca',
                grupo: 'VERDURAS Y HORTALIZAS',
                minimoKg: 800,
                maximoKg: 1100,
                promedioKg: 950,
              },
              {
                articulo: 'Zanahoria',
                grupo: 'VERDURAS Y HORTALIZAS',
                minimoKg: 1000,
                maximoKg: 1400,
                promedioKg: 1200.5,
              },
            ],
          },
          {
            fuenteId: 79,
            fuente: SANTA_HELENA,
            fecha: '2026-12-05',
            items: [
              {
                articulo: 'Mango Tommy',
                grupo: 'FRUTAS',
                minimoKg: 1,
                maximoKg: 2,
                promedioKg: 1.5,
              },
            ],
          },
        ],
      });
    });

    it('answers 404 sin_mercado for a town without SIPSA markets', async () => {
      const res = await app.request('/v1/precios/sipsa?municipio=11001');
      expect(res.status).toBe(404);
      expect(await res.json()).toEqual({ error: 'sin_mercado' });
    });

    it('answers 400 municipio_invalido for a code that is not five digits', async () => {
      const res = await app.request('/v1/precios/sipsa?municipio=5001');
      expect(res.status).toBe(400);
      expect(await res.json()).toEqual({ error: 'municipio_invalido' });
    });

    it('leaves /v1/precios on the Corabastos bulletin', async () => {
      const res = await app.request('/v1/precios');
      expect(await res.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
    });
  });
});
