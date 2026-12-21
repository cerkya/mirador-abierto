import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { Boletin, PreciosDeps } from '../precios/types.js';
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

const boletin: Boletin = {
  fecha: '2026-11-27',
  fuente: 'corabastos-boletin',
  items: [
    {
      producto: 'TOMATE MILANO',
      presentacion: 'KILO',
      cantidad: 1,
      precioExtra: 4500,
      precioPrimera: 4000,
      libraExtra: 2250,
      libraPrimera: 2000,
      variacion: 'baja',
    },
  ],
};

function appWith(leer: PreciosDeps['boletin']) {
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
    precios: { ...sinPrecios, boletin: leer },
    wifi: sinWifi,
    activas: sinActivas,
  });
}

describe('GET /v1/precios', () => {
  it('returns the latest bulletin with its date', async () => {
    const res = await appWith(async () => boletin).request('/v1/precios');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual(boletin);
  });

  it('returns an empty list when no bulletin was imported yet', async () => {
    const res = await appWith(async () => null).request('/v1/precios');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
  });

  it('answers 503 when the database fails', async () => {
    const res = await appWith(async () => {
      throw new Error('down');
    }).request('/v1/precios');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'precios_unavailable' });
  });

  it('asks for the weekly history and serves it per item, oldest first', async () => {
    const historia = [
      { fecha: '2026-11-13', libraPrimera: 2250 },
      { fecha: '2026-11-20', libraPrimera: 2100 },
      { fecha: '2026-11-27', libraPrimera: 2000 },
    ];
    const pedidos: unknown[] = [];
    const res = await appWith(async (fecha, opciones) => {
      pedidos.push([fecha, opciones]);
      return { ...boletin, items: [{ ...boletin.items[0], historia }] } as Boletin;
    }).request('/v1/precios');
    expect(pedidos).toEqual([[undefined, { historia: true }]]);
    const cuerpo = (await res.json()) as Boletin;
    expect(cuerpo.items[0]?.historia).toEqual(historia);
  });

  it('keeps every existing field of an item unchanged when history is present', async () => {
    const res = await appWith(async () => ({
      ...boletin,
      items: [{ ...boletin.items[0], historia: [{ fecha: '2026-11-27', libraPrimera: 2000 }] }],
    })).request('/v1/precios');
    const { historia: _h, ...resto } = ((await res.json()) as Boletin).items[0] ?? {};
    expect(resto).toEqual(boletin.items[0]);
  });

  it('omits historia when the source has none', async () => {
    const res = await appWith(async () => boletin).request('/v1/precios');
    expect(((await res.json()) as Boletin).items[0]).not.toHaveProperty('historia');
  });
});
