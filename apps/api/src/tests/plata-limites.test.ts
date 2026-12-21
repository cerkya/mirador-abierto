import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../app.js';
import {
  createCachePlata,
  ESPERA_MAX_MS,
  MAX_CONSULTAS_PLATA,
  MAX_EN_ESPERA,
  MAX_ENTRADAS,
  PlataOcupada,
  REINTENTO_PLATA_S,
  VIGENCIA_FALLA_MS,
} from '../plata/cache.js';
import type { ConsultaPlata, DatosPlata, PlataDeps } from '../plata/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { datosPlata, IMPORTADO_SECOP } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const AHORA = new Date('2026-11-30T12:00:00Z');

function appWith(plata: PlataDeps) {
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
    plata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    now: () => AHORA,
  });
}

function caida(
  error: () => Promise<never>,
  version: () => Promise<Date | null> = async () => IMPORTADO_SECOP,
) {
  const vistas: ConsultaPlata[] = [];
  let versiones = 0;
  const deps: PlataDeps = {
    version: async () => {
      versiones += 1;
      return version();
    },
    resumir: async (consulta) => {
      vistas.push(consulta);
      return error();
    },
  };
  return { deps, vistas, versiones: () => versiones };
}

function retenida(colgadas: string[] = []) {
  const vistas: ConsultaPlata[] = [];
  const pendientes: ((datos: DatosPlata) => void)[] = [];
  let versiones = 0;
  let abierta = false;
  const deps: PlataDeps = {
    version: async () => {
      versiones += 1;
      return IMPORTADO_SECOP;
    },
    resumir: (consulta) => {
      vistas.push(consulta);
      if (colgadas.includes(consulta.ciudad)) return new Promise(() => {});
      if (abierta) return Promise.resolve(datosPlata({ ciudad: consulta.ciudad }));
      return new Promise((listo) => pendientes.push(listo));
    },
  };
  function abrir() {
    abierta = true;
    for (const listo of pendientes.splice(0)) listo(datosPlata());
  }
  return { deps, vistas, abrir, versiones: () => versiones };
}

function llenarEspera(app: ReturnType<typeof appWith>) {
  return Array.from({ length: MAX_CONSULTAS_PLATA + MAX_EN_ESPERA }, (_, i) =>
    app.request(`/v1/plata?ciudad=Pueblo${i}`),
  );
}

async function esperarConsultas(vistas: ConsultaPlata[], n: number) {
  for (let i = 0; i < 50 && vistas.length < n; i++) await new Promise((r) => setTimeout(r, 1));
  expect(vistas).toHaveLength(n);
}

describe('GET /v1/plata during an outage', () => {
  it('runs a failing query once for repeated calls within the window and answers 503 to each', async () => {
    const { deps, vistas, versiones } = caida(async () => {
      throw new Error('statement timeout');
    });
    const app = appWith(deps);
    for (let i = 0; i < 5; i++) {
      const res = await app.request('/v1/plata?ciudad=Cali');
      expect(res.status).toBe(503);
      expect(await res.json()).toEqual({ error: 'plata_unavailable' });
    }
    expect(vistas).toEqual([{ ciudad: 'CALI', anio: 2026 }]);
    expect(versiones()).toBe(1);
  });

  it('runs a query that times out once for repeated calls within the window', async () => {
    const { deps, vistas } = caida(
      () =>
        new Promise((_, falla) =>
          setTimeout(() => falla(new Error('canceling statement due to statement timeout')), 5),
        ),
    );
    const app = appWith(deps);
    for (let i = 0; i < 4; i++)
      expect((await app.request('/v1/plata?ciudad=Cali')).status).toBe(503);
    expect(vistas).toHaveLength(1);
  });

  it('keeps the failure of the import history read too, asking the database once', async () => {
    const { deps, vistas, versiones } = caida(
      async () => {
        throw new Error('down');
      },
      async () => {
        throw new Error('down');
      },
    );
    const app = appWith(deps);
    for (let i = 0; i < 3; i++)
      expect((await app.request('/v1/plata?ciudad=Cali')).status).toBe(503);
    expect(versiones()).toBe(1);
    expect(vistas).toEqual([]);
  });

  it('keeps failures before the first import too', async () => {
    const { deps, vistas } = caida(
      async () => {
        throw new Error('down');
      },
      async () => null,
    );
    const app = appWith(deps);
    for (let i = 0; i < 3; i++)
      expect((await app.request('/v1/plata?ciudad=Cali')).status).toBe(503);
    expect(vistas).toHaveLength(1);
  });

  it('keeps each failure per town and year', async () => {
    const { deps, vistas } = caida(async () => {
      throw new Error('down');
    });
    const app = appWith(deps);
    await app.request('/v1/plata?ciudad=Cali');
    await app.request('/v1/plata?ciudad=Cali&anio=2025');
    await app.request('/v1/plata?ciudad=Pasto');
    await app.request('/v1/plata?ciudad=Cali');
    expect(vistas.map((v) => `${v.ciudad}:${v.anio}`)).toEqual([
      'CALI:2026',
      'CALI:2025',
      'PASTO:2026',
    ]);
  });
});

describe('createCachePlata failure window', () => {
  it('asks again once the window has passed and then keeps the success', async () => {
    let reloj = AHORA.getTime();
    let falla = true;
    const vistas: ConsultaPlata[] = [];
    const cache = createCachePlata(
      {
        version: async () => IMPORTADO_SECOP,
        resumir: async (consulta) => {
          vistas.push(consulta);
          if (falla) throw new Error('down');
          return datosPlata();
        },
      },
      () => reloj,
    );
    const cali = { ciudad: 'CALI', anio: 2026 };
    await expect(cache(cali)).rejects.toThrow();
    falla = false;
    reloj += VIGENCIA_FALLA_MS - 1;
    await expect(cache(cali)).rejects.toThrow();
    expect(vistas).toHaveLength(1);
    reloj += 1;
    await expect(cache(cali)).resolves.toEqual(datosPlata());
    await expect(cache(cali)).resolves.toEqual(datosPlata());
    expect(vistas).toHaveLength(2);
  });

  it('holds at most MAX_ENTRADAS failures', async () => {
    const vistas: string[] = [];
    const cache = createCachePlata({
      version: async () => IMPORTADO_SECOP,
      resumir: async (c) => {
        vistas.push(c.ciudad);
        throw new Error('down');
      },
    });
    for (let i = 0; i <= MAX_ENTRADAS; i++)
      await expect(cache({ ciudad: `T${i}`, anio: 2026 })).rejects.toThrow();
    await expect(cache({ ciudad: `T${MAX_ENTRADAS}`, anio: 2026 })).rejects.toThrow();
    expect(vistas).toHaveLength(MAX_ENTRADAS + 1);
    await expect(cache({ ciudad: 'T0', anio: 2026 })).rejects.toThrow();
    expect(vistas).toHaveLength(MAX_ENTRADAS + 2);
  });
});

describe('GET /v1/plata simultaneous first requests', () => {
  it('reads the database once when several uncached towns arrive together', async () => {
    const { deps, vistas, abrir, versiones } = retenida();
    const app = appWith(deps);
    const pedidos = ['Cali', 'Pasto', 'Neiva', 'Tunja', 'Yopal'].map((c) =>
      app.request(`/v1/plata?ciudad=${c}`),
    );
    await esperarConsultas(vistas, MAX_CONSULTAS_PLATA);
    expect(versiones()).toBe(MAX_CONSULTAS_PLATA);
    abrir();
    const estados = (await Promise.all(pedidos)).map((r) => r.status).sort();
    expect(estados).toEqual([200, 200, 200, 200, 200]);
    expect(vistas).toHaveLength(5);
  });

  it('serves two towns asked at the same time, as before the cap', async () => {
    const { deps, vistas, abrir } = retenida();
    const app = appWith(deps);
    const cali = app.request('/v1/plata?ciudad=Cali');
    const pasto = app.request('/v1/plata?ciudad=Pasto');
    await esperarConsultas(vistas, 1);
    abrir();
    const [a, b] = await Promise.all([cali, pasto]);
    expect([a.status, b.status]).toEqual([200, 200]);
    expect((await b.json()).plata.ciudad).toBe('PASTO');
  });
});

describe('GET /v1/plata concurrency cap', () => {
  it(`answers 503 with Retry-After at once past ${MAX_EN_ESPERA} waiting callers, reading nothing`, async () => {
    const { deps, vistas, abrir, versiones } = retenida();
    const app = appWith(deps);
    const enFila = llenarEspera(app);
    await esperarConsultas(vistas, MAX_CONSULTAS_PLATA);
    const res = await app.request('/v1/plata?ciudad=Cali');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'plata_unavailable' });
    expect(res.headers.get('retry-after')).toBe(String(REINTENTO_PLATA_S));
    expect(versiones()).toBe(MAX_CONSULTAS_PLATA);
    abrir();
    for (const r of await Promise.all(enFila)) expect(r.status).toBe(200);
  });

  it('answers the busy share page with 503 and Retry-After without asking the database', async () => {
    const { deps, vistas, abrir, versiones } = retenida();
    const app = appWith(deps);
    const enFila = llenarEspera(app);
    await esperarConsultas(vistas, MAX_CONSULTAS_PLATA);
    const res = await app.request('/ver/plata/Cali/2026');
    expect(res.status).toBe(503);
    expect(res.headers.get('retry-after')).toBe(String(REINTENTO_PLATA_S));
    expect(versiones()).toBe(MAX_CONSULTAS_PLATA);
    abrir();
    await Promise.all(enFila);
  });

  it('answers a failing share page with 503 and no Retry-After, as before', async () => {
    const { deps } = caida(async () => {
      throw new Error('down');
    });
    const res = await appWith(deps).request('/ver/plata/Cali/2026');
    expect(res.status).toBe(503);
    expect(res.headers.get('retry-after')).toBeNull();
  });

  it('never keeps a refusal for being busy, so the town is asked once there is room', async () => {
    const { deps, vistas, abrir } = retenida();
    const app = appWith(deps);
    const enFila = llenarEspera(app);
    await esperarConsultas(vistas, MAX_CONSULTAS_PLATA);
    expect((await app.request('/v1/plata?ciudad=Cali')).status).toBe(503);
    abrir();
    await Promise.all(enFila);
    expect((await app.request('/v1/plata?ciudad=Cali')).status).toBe(200);
    expect(vistas.at(-1)).toEqual({ ciudad: 'CALI', anio: 2026 });
  });

  it('lets an identical request share a running query instead of waiting', async () => {
    const { deps, vistas, abrir } = retenida();
    const app = appWith(deps);
    const lenta = app.request('/v1/plata?ciudad=Pueblo0');
    await esperarConsultas(vistas, MAX_CONSULTAS_PLATA);
    const igual = app.request('/v1/plata?ciudad=Pueblo0');
    abrir();
    expect((await igual).status).toBe(200);
    expect((await lenta).status).toBe(200);
    expect(vistas).toHaveLength(1);
  });
});

describe('createCachePlata waiting bounds', () => {
  it(`refuses a caller that waited ${ESPERA_MAX_MS} ms with PlataOcupada, without reading anything`, async () => {
    vi.useFakeTimers();
    try {
      const { deps, vistas, abrir, versiones } = retenida();
      const cache = createCachePlata(deps);
      const lenta = cache({ ciudad: 'LENTA', anio: 2026 });
      await vi.advanceTimersByTimeAsync(0);
      const espera = cache({ ciudad: 'CALI', anio: 2026 }).catch((e: unknown) => e);
      await vi.advanceTimersByTimeAsync(ESPERA_MAX_MS - 1);
      expect(vistas).toHaveLength(1);
      await vi.advanceTimersByTimeAsync(1);
      const rechazo = await espera;
      expect(rechazo).toBeInstanceOf(PlataOcupada);
      expect((rechazo as PlataOcupada).segundos).toBe(REINTENTO_PLATA_S);
      expect(versiones()).toBe(1);
      abrir();
      await lenta;
      await expect(cache({ ciudad: 'CALI', anio: 2026 })).resolves.toMatchObject({
        ciudad: 'CALI',
      });
    } finally {
      vi.useRealTimers();
    }
  });

  it('never runs two summaries at once, even when one takes longer than the statement timeout', async () => {
    vi.useFakeTimers();
    try {
      let vivos = 0;
      let maximo = 0;
      const cache = createCachePlata({
        version: async () => IMPORTADO_SECOP,
        resumir: async () => {
          vivos += 1;
          maximo = Math.max(maximo, vivos);
          await new Promise((listo) => setTimeout(listo, 19_000));
          vivos -= 1;
          return datosPlata();
        },
      });
      void cache({ ciudad: 'BOGOTA', anio: 2026 }).catch(() => {});
      await vi.advanceTimersByTimeAsync(12_001);
      void cache({ ciudad: 'MEDELLIN', anio: 2026 }).catch(() => {});
      await vi.advanceTimersByTimeAsync(1_000);
      expect(maximo).toBe(MAX_CONSULTAS_PLATA);
    } finally {
      vi.useRealTimers();
    }
  });
});
