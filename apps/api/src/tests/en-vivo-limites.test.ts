import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { limiteAnonimo } from '../llaves/anonimos.js';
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
const PARADEROS = 70;
const codigo = (i: number) => `P${String(i).padStart(3, '0')}`;
const vivas = (id: string) => [
  `/v1/paraderos/${id}/llegadas`,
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
    paraderos: conFilas(Array.from({ length: PARADEROS }, (_, i) => fila({ codigo: codigo(i) }))),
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

const desde = (ip = IP, headers: Record<string, string> = {}) => ({
  headers: { 'CF-Connecting-IP': ip, ...headers },
});

async function estados(app: ReturnType<typeof armar>['app'], rutas: string[], ip = IP) {
  const respuestas = await Promise.all(rutas.map((r) => app.request(r, desde(ip))));
  return respuestas.map((r) => r.status);
}

async function sondear(
  app: ReturnType<typeof armar>['app'],
  reloj: { ahora: Date },
  paradas: string[],
  cadaMs: number,
  duranteMs: number,
) {
  const vistos = new Set<number>();
  const inicio = reloj.ahora.getTime();
  for (let t = 0; t <= duranteMs; t += cadaMs) {
    reloj.ahora = new Date(inicio + t);
    for (const s of await estados(app, paradas.flatMap(vivas))) vistos.add(s);
  }
  return vistos;
}

describe('keyless limit on live stop data', () => {
  it('serves 50 phones behind one IP, each polling its own stop every 20 s for 3 minutes', async () => {
    const reloj = { ahora: new Date(MINUTO + 45_000) };
    const { app } = armar(reloj);
    const paradas = Array.from({ length: 50 }, (_, i) => `zonal-${codigo(i)}`);

    expect(await sondear(app, reloj, paradas, 20_000, 180_000)).toEqual(new Set([200]));
  });

  it('serves 50 phones behind one IP polling the same stop together, asking OTP once per answer', async () => {
    const reloj = { ahora: new Date(MINUTO + 45_000) };
    const { app, otp } = armar(reloj);
    const paradas = Array.from({ length: 50 }, () => `zonal-${codigo(0)}`);

    expect(await sondear(app, reloj, paradas, 30_000, 180_000)).toEqual(new Set([200]));
    expect(otp.llamadas.length).toBeLessThanOrEqual(7 * 3);
  });

  it('limits one client sweeping distinct stops to 60 a minute and asks OTP nothing for the refused ones', async () => {
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const { app, otp } = armar(reloj);

    for (let i = 0; i < 60; i++) {
      expect(await estados(app, vivas(`zonal-${codigo(i)}`))).toEqual([200, 200, 200]);
    }
    const preguntadas = otp.llamadas.length;

    for (let i = 60; i < PARADEROS; i++) {
      for (const ruta of vivas(`zonal-${codigo(i)}`)) {
        const res = await app.request(ruta, desde());
        expect(res.status).toBe(429);
        expect(await res.json()).toEqual({ error: 'limite_excedido' });
        expect(res.headers.get('Retry-After')).toBe('45');
      }
    }
    expect((await app.request('/v1/paraderos/zonal-NOEXISTE/llegadas', desde())).status).toBe(429);
    expect(otp.llamadas.length).toBe(preguntadas);

    expect(await estados(app, vivas(`zonal-${codigo(0)}`))).toEqual([200, 200, 200]);
    expect(await estados(app, vivas(`zonal-${codigo(65)}`), '190.85.1.2')).toEqual([200, 200, 200]);
    reloj.ahora = new Date(MINUTO + 60_000);
    expect(await estados(app, vivas(`zonal-${codigo(65)}`))).toEqual([200, 200, 200]);
  });

  it('caps every keyless live call from one IP at 600 a minute, so a failing OTP is not hammered', async () => {
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const otp = otpFalso(() => new Error('connect ECONNREFUSED'));
    const { app } = armar(reloj, {
      otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
    });
    const ruta = `/v1/paraderos/zonal-${codigo(0)}/llegadas`;

    for (let i = 0; i < 600; i++) expect((await app.request(ruta, desde())).status).toBe(503);
    for (const r of [ruta, '/v1/paraderos/zonal-NOEXISTE/novedades']) {
      const res = await app.request(r, desde());
      expect(res.status).toBe(429);
      expect(await res.json()).toEqual({ error: 'limite_excedido' });
      expect(res.headers.get('Retry-After')).toBe('45');
    }
    expect(otp.llamadas).toHaveLength(600);
    expect((await app.request(ruta, desde('190.85.1.2'))).status).toBe(503);
    expect((await app.request('/v1/precios', desde())).status).toBe(200);
  });

  it('counts unknown stop ids as distinct stops', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { paraderosEnVivoPorMinuto: 2 });

    expect((await app.request('/v1/paraderos/zonal-X1/llegadas', desde())).status).toBe(404);
    expect((await app.request('/v1/paraderos/zonal-X2/novedades', desde())).status).toBe(404);
    expect((await app.request('/v1/paraderos/zonal-X3/llegadas', desde())).status).toBe(429);
    expect((await app.request('/v1/paraderos/zonal-X1/llegadas', desde())).status).toBe(404);
  });
});

describe('limits outside live stop data stay as they were', () => {
  it('keeps 30 keyless calls a minute per IP on every other /v1 route, untouched by live polling', async () => {
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const { app } = armar(reloj);
    for (let i = 0; i < 20; i++) await estados(app, vivas(`zonal-${codigo(i)}`));

    const otras = [
      '/v1/precios',
      '/v1/paraderos/zonal-P001/salidas',
      '/v1/rutas?desde=zonal-P001&hasta=zonal-P002',
      '/v1/paraderos',
      '/v1/paraderos/zonal-P001/llegadas/',
      '/v1/nada',
    ];
    for (let i = 0; i < 30; i++) {
      expect((await app.request(otras[i % otras.length] ?? '', desde())).status).not.toBe(429);
    }
    for (const ruta of otras) {
      const res = await app.request(ruta, desde());
      expect(res.status).toBe(429);
      expect(await res.json()).toEqual({ error: 'limite_excedido' });
      expect(res.headers.get('Retry-After')).toBe('45');
    }
    expect((await app.request('/v1/precios', desde('190.85.1.2'))).status).toBe(200);
  });

  it('keeps the anonimosPorMinuto setting for other routes and does not apply it to live data', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { anonimosPorMinuto: 1 });

    expect((await app.request('/v1/precios', desde())).status).toBe(200);
    expect((await app.request('/v1/precios', desde())).status).toBe(429);
    expect(await estados(app, vivas(`zonal-${codigo(0)}`))).toEqual([200, 200, 200]);
    expect(await estados(app, vivas(`zonal-${codigo(1)}`))).toEqual([200, 200, 200]);
  });

  it('keeps counting every keyed call on live data against the key and recording its usage', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir({ porMinuto: 3 });
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const { app } = armar(reloj, { llaves, anonimosPorMinuto: 1 });
    const conLlave = desde(IP, { Authorization: `Bearer ${llave}` });
    const ruta = `/v1/paraderos/zonal-${codigo(0)}/llegadas`;

    for (let i = 0; i < 3; i++) expect((await app.request(ruta, conLlave)).status).toBe(200);
    const res = await app.request(ruta, conLlave);
    expect(res.status).toBe(429);
    expect(res.headers.get('Retry-After')).toBe('45');
    expect(llaves.usos).toEqual(
      Array.from({ length: 3 }, () => ({
        id,
        dia: '2026-12-18',
        ruta: '/v1/paraderos/:id/llegadas',
      })),
    );
  });

  it('keeps refusing a bad key or a key in the URL on live data, and lets the internal token through', async () => {
    const token = 'interno-'.padEnd(40, 'x');
    const reloj = { ahora: new Date(MINUTO) };
    const { app } = armar(reloj, { tokenInterno: token });
    const ruta = `/v1/paraderos/zonal-${codigo(0)}/llegadas`;

    const mala = await app.request(ruta, desde(IP, { Authorization: 'Bearer x' }));
    expect(mala.status).toBe(401);
    expect(await mala.json()).toEqual({ error: 'api_key_invalida' });
    expect((await app.request(`${ruta}?api_key=x`, desde())).status).toBe(401);
    expect((await app.request(ruta, desde(IP, { Authorization: `Bearer ${token}` }))).status).toBe(
      200,
    );
  });
});

describe('limiteAnonimo with an item', () => {
  const T = Date.parse('2026-11-30T12:00:00Z');

  it('charges an item once per window and lets its repeats through past the limit', () => {
    const limite = limiteAnonimo(2);
    expect(limite('a', T, 's1')).toBe(0);
    expect(limite('a', T + 1_000, 's1')).toBe(0);
    expect(limite('a', T + 2_000, 's2')).toBe(0);
    expect(limite('a', T + 3_000, 's3')).toBe(57_000);
    expect(limite('a', T + 4_000, 's1')).toBe(0);
    expect(limite('a', T + 5_000, 's2')).toBe(0);
    expect(limite('a', T + 60_000, 's3')).toBe(0);
    expect(limite('a', T + 61_000, 's1')).toBe(0);
    expect(limite('a', T + 62_000, 's2')).toBe(60_000 - 2_000);
  });

  it('still counts every call when no item is given', () => {
    const limite = limiteAnonimo(1);
    expect(limite('a', T)).toBe(0);
    expect(limite('a', T)).toBe(60_000);
  });
});
