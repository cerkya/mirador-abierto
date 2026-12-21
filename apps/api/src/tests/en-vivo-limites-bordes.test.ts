import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { llavesFalsas } from './llaves-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { conFilas, fila } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { datosRadio, otpFalso } from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const MINUTO = Date.parse('2026-12-18T15:00:00Z');
const IP = '190.85.1.1';
const codigo = (i: number) => `P${String(i).padStart(3, '0')}`;
const parada = (i: number) => `zonal-${codigo(i)}`;
const llegadas = (id: string) => `/v1/paraderos/${id}/llegadas`;
const vivas = (id: string) => [
  llegadas(id),
  `/v1/paraderos/${id}/buses?ruta=C15`,
  `/v1/paraderos/${id}/novedades`,
];

function armar(reloj: { ahora: Date }, extra: Partial<AppDeps> = {}) {
  const otp = otpFalso(() => ({ body: datosRadio([]) }));
  const app = createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: conFilas(Array.from({ length: 130 }, (_, i) => fila({ codigo: codigo(i) }))),
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
    now: () => reloj.ahora,
    ...extra,
  });
  return { app, otp };
}

type App = ReturnType<typeof armar>['app'];

async function estado(
  app: App,
  ruta: string,
  init: { method?: string; headers?: Record<string, string> } = {},
) {
  const res = await app.request(ruta, {
    method: init.method ?? 'GET',
    headers: { 'CF-Connecting-IP': IP, ...init.headers },
  });
  return res.status;
}

describe('phones sharing a carrier IP', () => {
  it('serves 50 phones at the app cadence with staggered starts for 10 minutes', async () => {
    const inicio = MINUTO + 45_000;
    const reloj = { ahora: new Date(inicio) };
    const { app } = armar(reloj);
    const eventos: { t: number; ruta: string }[] = [];
    for (let i = 0; i < 50; i++) {
      const fase = (i * 617) % 30_000;
      const [llegada = '', buses = '', novedades = ''] = vivas(parada(i));
      for (let t = fase; t <= 600_000; t += 30_000) eventos.push({ t, ruta: llegada });
      for (let t = fase; t <= 600_000; t += 30_000) eventos.push({ t, ruta: buses });
      for (let t = fase; t <= 600_000; t += 60_000) eventos.push({ t, ruta: novedades });
    }
    eventos.sort((a, b) => a.t - b.t);

    const vistos = new Set<number>();
    for (const { t, ruta } of eventos) {
      reloj.ahora = new Date(inicio + t);
      vistos.add(await estado(app, ruta));
    }
    expect(vistos).toEqual(new Set([200]));
  });

  it('lets 50 phones poll the three routes four times in one minute and refuses call 601', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj);
    const vistos = new Set<number>();
    for (const t of [0, 15_000, 30_000, 45_000]) {
      reloj.ahora = new Date(MINUTO + t);
      for (let i = 0; i < 50; i++)
        for (const ruta of vivas(parada(i))) vistos.add(await estado(app, ruta));
    }
    expect(vistos).toEqual(new Set([200]));
    expect(await estado(app, llegadas(parada(0)))).toBe(429);
  });
});

describe('what counts as live stop data', () => {
  it.each([
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'OPTIONS',
  ])('keeps %s on a live path on the 30-a-minute bucket', async (method) => {
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const { app } = armar(reloj, { paraderosEnVivoPorMinuto: 1 });

    for (let i = 0; i < 30; i++)
      expect(await estado(app, llegadas(parada(1)), { method })).toBe(404);
    expect(await estado(app, llegadas(parada(1)), { method })).toBe(429);
    expect(await estado(app, llegadas(parada(2)))).toBe(200);
  });

  it('counts HEAD on a live path as live data, like GET', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app, otp } = armar(reloj, { anonimosPorMinuto: 1, paraderosEnVivoPorMinuto: 1 });

    expect(await estado(app, llegadas(parada(1)), { method: 'HEAD' })).toBe(200);
    expect(otp.llamadas).toHaveLength(1);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);
    expect(await estado(app, '/v1/precios')).toBe(200);
  });

  it('charges every spelling of a stop id to one slot and asks OTP once', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app, otp } = armar(reloj, { paraderosEnVivoPorMinuto: 1 });

    for (const id of ['zonal-P001', 'zonal%2DP001', 'zonal-P00%31', '%7Aonal-P001'])
      expect(await estado(app, llegadas(id))).toBe(200);
    expect(otp.llamadas).toHaveLength(1);
    expect(await estado(app, llegadas('zonal%2DP002'))).toBe(429);
  });

  it('counts an encoded route word as live data', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { anonimosPorMinuto: 1, paraderosEnVivoPorMinuto: 1 });

    expect(await estado(app, '/v1/paraderos/zonal-P001/llegada%73')).toBe(200);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);
    expect(await estado(app, '/v1/precios')).toBe(200);
  });

  it.each([
    '/v1/paraderos/zonal-P001/llegadas/',
    '/v1/paraderos/zonal-P001/llegadas%2F',
    '/v1/paraderos/zonal-P001/LLEGADAS',
    '/v1/paraderos/zonal-P001/llegadas.json',
    '/v1/paraderos//llegadas',
    `/v1/paraderos/${'x'.repeat(65)}/llegadas`,
  ])('charges %s to the 30-a-minute bucket', async (ruta) => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { anonimosPorMinuto: 1, paraderosEnVivoPorMinuto: 1 });

    expect(await estado(app, ruta)).toBe(404);
    expect(await estado(app, '/v1/precios')).toBe(429);
    expect(await estado(app, llegadas(parada(2)))).toBe(200);
  });

  it('charges a 64-character id to the live allowance', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { anonimosPorMinuto: 1, paraderosEnVivoPorMinuto: 1 });

    expect(await estado(app, llegadas('x'.repeat(64)))).toBe(404);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);
    expect(await estado(app, '/v1/precios')).toBe(200);
  });
});

describe('the keyless buckets and the keys stay apart', () => {
  it('keeps live data open after the 30-a-minute bucket is spent, and the other way round', async () => {
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const { app } = armar(reloj, { paraderosEnVivoPorMinuto: 1 });

    for (let i = 0; i < 30; i++) expect(await estado(app, '/v1/precios')).toBe(200);
    expect(await estado(app, '/v1/precios')).toBe(429);
    expect(await estado(app, llegadas(parada(1)))).toBe(200);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);

    reloj.ahora = new Date(MINUTO + 60_000);
    expect(await estado(app, llegadas(parada(1)))).toBe(200);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);
    expect(await estado(app, '/v1/precios')).toBe(200);
  });

  it('counts a keyed live call on the key even when the IP has spent its live allowance', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: 2 });
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { llaves, paraderosEnVivoPorMinuto: 1 });
    const conLlave = { headers: { Authorization: `Bearer ${llave}` } };

    expect(await estado(app, llegadas(parada(1)))).toBe(200);
    expect(await estado(app, llegadas(parada(2)))).toBe(429);
    expect(await estado(app, llegadas(parada(3)), conLlave)).toBe(200);
    expect(await estado(app, llegadas(parada(4)), conLlave)).toBe(200);
    expect(await estado(app, llegadas(parada(5)), conLlave)).toBe(429);
    expect(await estado(app, llegadas(parada(1)))).toBe(200);
  });
});

describe('what one IP can ask OTP for in a minute', () => {
  it('reaches 60 stops and seven OTP queries a stop, and nothing for the stops refused', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app, otp } = armar(reloj);

    for (const t of [0, 20_000, 40_000]) {
      reloj.ahora = new Date(MINUTO + t);
      for (let i = 0; i < 60; i++)
        for (const ruta of vivas(parada(i))) expect(await estado(app, ruta)).toBe(200);
      for (const ruta of vivas(parada(60 + t / 20_000))) expect(await estado(app, ruta)).toBe(429);
    }
    expect(otp.llamadas).toHaveLength(60 * 7);
  });
});
