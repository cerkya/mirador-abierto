import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { MercadoSipsa, PreciosDeps, PreciosSipsa } from '../precios/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const mercado: MercadoSipsa = {
  municipioId: '05001',
  municipio: 'MEDELLÍN',
  departamento: 'ANTIOQUIA',
  fuenteId: 56,
  fuente: 'Medellín, Central Mayorista de Antioquia',
  fecha: '2026-12-07',
};

const medellin: PreciosSipsa = {
  municipioId: '05001',
  municipio: 'MEDELLÍN',
  departamento: 'ANTIOQUIA',
  mercados: [
    {
      fuenteId: 56,
      fuente: 'Medellín, Central Mayorista de Antioquia',
      fecha: '2026-12-07',
      items: [
        {
          articulo: 'Cebolla junca',
          grupo: 'VERDURAS Y HORTALIZAS',
          minimoKg: 1200,
          maximoKg: 1500,
          promedioKg: 1350,
        },
        {
          articulo: 'Papa criolla',
          grupo: 'TUBÉRCULOS, RAÍCES Y PLÁTANOS',
          minimoKg: null,
          maximoKg: null,
          promedioKg: 2800,
        },
      ],
    },
  ],
};

const caido = async (): Promise<never> => {
  throw new Error('down');
};

function appWith(precios: Partial<PreciosDeps>) {
  return createApp({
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
    precios: { ...sinPrecios, ...precios },
    wifi: sinWifi,
    activas: sinActivas,
  });
}

describe('GET /v1/precios/sipsa/mercados', () => {
  it('lists every SIPSA market with its town and latest day', async () => {
    const res = await appWith({ mercadosSipsa: async () => [mercado] }).request(
      '/v1/precios/sipsa/mercados',
    );
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fuente: 'dane-sipsa', mercados: [mercado] });
  });

  it('answers an empty list before the first import', async () => {
    const res = await appWith({}).request('/v1/precios/sipsa/mercados');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fuente: 'dane-sipsa', mercados: [] });
  });

  it('answers 503 when the database fails', async () => {
    const res = await appWith({ mercadosSipsa: caido }).request('/v1/precios/sipsa/mercados');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'precios_unavailable' });
  });
});

describe('GET /v1/precios/sipsa?municipio=', () => {
  it("returns the town's markets on their latest day, null prices included", async () => {
    const pedidos: string[] = [];
    const res = await appWith({
      sipsa: async (municipioId) => {
        pedidos.push(municipioId);
        return medellin;
      },
    }).request('/v1/precios/sipsa?municipio=05001');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fuente: 'dane-sipsa', ...medellin });
    expect(pedidos).toEqual(['05001']);
  });

  it.each([
    ['missing', ''],
    ['empty', '?municipio='],
    ['four digits', '?municipio=5001'],
    ['six digits', '?municipio=050010'],
    ['letters', '?municipio=0500a'],
    ['a name', '?municipio=Medellin'],
  ])('answers 400 municipio_invalido when municipio is %s, without reading the database', async (_caso, query) => {
    const pedidos: string[] = [];
    const res = await appWith({
      sipsa: async (municipioId) => {
        pedidos.push(municipioId);
        return medellin;
      },
    }).request(`/v1/precios/sipsa${query}`);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'municipio_invalido' });
    expect(pedidos).toEqual([]);
  });

  it('answers 404 sin_mercado for a town without SIPSA prices', async () => {
    const res = await appWith({ sipsa: async () => null }).request(
      '/v1/precios/sipsa?municipio=99999',
    );
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'sin_mercado' });
  });

  it('answers 503 when the database fails', async () => {
    const res = await appWith({ sipsa: caido }).request('/v1/precios/sipsa?municipio=05001');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'precios_unavailable' });
  });
});
