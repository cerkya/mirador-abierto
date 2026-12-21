import { describe, expect, it } from 'vitest';
import { mesBogota } from '../activas/mes.js';
import { createApp } from '../app.js';
import { conActivas, sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(activas = sinActivas, ahora = '2026-12-15T12:00:00Z') {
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
    precios: sinPrecios,
    wifi: sinWifi,
    activas,
    now: () => new Date(ahora),
  });
}

describe('mesBogota', () => {
  it('uses the Bogota calendar month, not the UTC one', () => {
    expect(mesBogota(new Date('2026-12-15T12:00:00Z'))).toBe('2026-12');
    expect(mesBogota(new Date('2026-12-01T04:59:59Z'))).toBe('2026-11');
    expect(mesBogota(new Date('2026-12-01T05:00:00Z'))).toBe('2026-12');
    expect(mesBogota(new Date('2027-01-01T04:59:59Z'))).toBe('2026-12');
  });
});

describe('POST /v1/activa', () => {
  it('answers 204 with no body and counts the Bogota month once', async () => {
    const { deps, llamadas } = conActivas();
    const res = await appWith(deps, '2026-12-01T03:00:00Z').request('/v1/activa', {
      method: 'POST',
    });
    expect(res.status).toBe(204);
    expect(await res.text()).toBe('');
    expect(llamadas).toEqual([['2026-11']]);
  });

  it('passes nothing from the request to the counter and ignores the body', async () => {
    const { deps, llamadas } = conActivas();
    const res = await appWith(deps).request('/v1/activa', {
      method: 'POST',
      headers: {
        'CF-Connecting-IP': '203.0.113.9',
        'User-Agent': 'mirador-android/1.0',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ install: 'abc-123' }),
    });
    expect(res.status).toBe(204);
    expect(llamadas).toEqual([['2026-12']]);
  });

  it('answers 503 when the counter fails', async () => {
    const res = await appWith({
      contar: async () => {
        throw new Error('db down');
      },
    }).request('/v1/activa', { method: 'POST' });
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'activas_unavailable' });
  });

  it('does not answer other methods and counts nothing', async () => {
    const { deps, llamadas } = conActivas();
    const app = appWith(deps);
    expect((await app.request('/v1/activa')).status).toBe(404);
    expect((await app.request('/v1/activa', { method: 'PUT' })).status).toBe(404);
    expect(llamadas).toEqual([]);
  });

  it('shares the keyless rate limit of /v1/*', async () => {
    const { deps, llamadas } = conActivas();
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
      activas: deps,
      anonimosPorMinuto: 1,
      now: () => new Date('2026-12-15T12:00:00Z'),
    });
    expect((await app.request('/v1/activa', { method: 'POST' })).status).toBe(204);
    expect((await app.request('/v1/activa', { method: 'POST' })).status).toBe(429);
    expect(llamadas).toHaveLength(1);
  });
});
