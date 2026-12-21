import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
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

describe('api', () => {
  const app = createApp({
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    version: '0.1.0',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
  });

  it('answers /healthz with ok and the database state', async () => {
    const res = await app.request('/healthz');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ status: 'ok', db: 'up', version: '0.1.0' });
  });

  it('reports 503 when the database is down', async () => {
    const down = createApp({
      precios: sinPrecios,
      wifi: sinWifi,
      activas: sinActivas,
      version: '0.1.0',
      checkDb: async () => false,
      latestRuns: async () => new Map(),
      aire: sinAire,
      clinicas: sinClinicas,
      empresas: sinEmpresas,
      medicamentos: sinMedicamentos,
      obras: sinObras,
      paraderos: sinParaderos,
      plata: sinPlata,
    });
    const res = await down.request('/healthz');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ status: 'degraded', db: 'down', version: '0.1.0' });
  });

  it('describes the API at /v1', async () => {
    const res = await app.request('/v1');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ name: 'mirador', version: '0.1.0' });
  });

  it('returns a JSON 404 for unknown paths', async () => {
    const res = await app.request('/nope');
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'not_found' });
  });
});
