import { describe, expect, it, vi } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { generarLlave } from '../llaves/llave.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { llavesFalsas } from './llaves-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const tablas = vi.hoisted(() => [] as (() => number)[]);

vi.mock('../llaves/anonimos.js', async (importOriginal) => {
  const real = await importOriginal<typeof import('../llaves/anonimos.js')>();
  return {
    ...real,
    limiteFallos: (...args: Parameters<typeof real.limiteFallos>) => {
      const limite = real.limiteFallos(...args);
      tablas.push(limite.clientesEnVuelo);
      return limite;
    },
  };
});

const MINUTO = Date.parse('2026-12-21T13:00:00Z');

function armar(extra: Partial<AppDeps> = {}) {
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
    activas: sinActivas,
    now: () => new Date(MINUTO + 15_000),
    ...extra,
  });
}

describe('in-flight lookup table through the API (finding 6)', () => {
  it('forgets each client after 11 simultaneous unknown keys whose lookups end on separate turns', async () => {
    const llaves = llavesFalsas();
    const buscar = llaves.buscar;
    llaves.buscar = (hash) =>
      new Promise((ok, mal) => setImmediate(() => buscar(hash).then(ok, mal)));
    const app = armar({ llaves });
    const clientesEnVuelo = tablas.at(-1);
    const claves = Array.from({ length: 11 }, () => generarLlave().llave);

    for (let i = 0; i < 200; i++) {
      const respuestas = await Promise.all(
        claves.map((llave) =>
          app.request('/v1/precios', {
            headers: { 'CF-Connecting-IP': `198.18.0.${i}`, Authorization: `Bearer ${llave}` },
          }),
        ),
      );
      const rechazada = respuestas.filter((r) => r.status === 429);
      expect(respuestas.filter((r) => r.status === 401)).toHaveLength(10);
      expect(rechazada.map((r) => r.headers.get('Retry-After'))).toEqual(['45']);
    }

    expect(llaves.llamadas).toBe(2_000);
    expect(clientesEnVuelo?.()).toBe(0);
  });
});
