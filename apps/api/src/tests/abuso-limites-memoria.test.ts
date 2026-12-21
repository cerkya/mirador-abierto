import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { limiteFallos } from '../llaves/anonimos.js';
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

const MINUTO = Date.parse('2026-12-21T13:00:00Z');
const ahora = () => MINUTO + 15_000;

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
    now: () => new Date(ahora()),
    ...extra,
  });
}

const desde = (ip: string, headers: Record<string, string> = {}) => ({
  headers: { 'CF-Connecting-IP': ip, ...headers },
});

describe('in-flight lookup table (finding 6)', () => {
  it('forgets a client once its lookups end, also when a woken waiter is refused', async () => {
    const fallos = limiteFallos(10, 1_000);
    const reservas = await Promise.all(
      Array.from({ length: 10 }, () => fallos.reservar('203.0.113.80', ahora)),
    );
    expect(reservas).toEqual(Array(10).fill(0));
    const espera = fallos.reservar('203.0.113.80', ahora);
    for (let i = 0; i < 10; i++) fallos.soltar('203.0.113.80', ahora(), true);
    expect(await espera).toBe(45_000);
    expect(fallos.clientesEnVuelo()).toBe(0);
  });

  it('forgets a client whose woken waiter takes the freed slot and finishes', async () => {
    const fallos = limiteFallos(10, 1_000);
    await Promise.all(Array.from({ length: 10 }, () => fallos.reservar('203.0.113.81', ahora)));
    const espera = fallos.reservar('203.0.113.81', ahora);
    for (let i = 0; i < 10; i++) fallos.soltar('203.0.113.81', ahora(), false);
    expect(await espera).toBe(0);
    fallos.soltar('203.0.113.81', ahora(), false);
    expect(fallos.clientesEnVuelo()).toBe(0);
  });

  it('forgets a client whose waiter gave up after the wait', async () => {
    const fallos = limiteFallos(1, 20);
    expect(await fallos.reservar('203.0.113.82', ahora)).toBe(0);
    expect(await fallos.reservar('203.0.113.82', ahora)).toBe(20);
    fallos.soltar('203.0.113.82', ahora(), false);
    expect(fallos.clientesEnVuelo()).toBe(0);
  });

  it('holds at most maxClientes clients with lookups in flight, dropping the least recent', async () => {
    const fallos = limiteFallos(10, 1_000, 2);
    for (const ip of ['203.0.113.83', '203.0.113.84', '203.0.113.85']) {
      expect(await fallos.reservar(ip, ahora)).toBe(0);
    }
    expect(fallos.clientesEnVuelo()).toBe(2);
  });

  it('forgets a client when the failures land one by one while a waiter keeps waking', async () => {
    const fallos = limiteFallos(10, 1_000);
    await Promise.all(Array.from({ length: 10 }, () => fallos.reservar('203.0.113.86', ahora)));
    const espera = fallos.reservar('203.0.113.86', ahora);
    for (let i = 0; i < 10; i++) {
      fallos.soltar('203.0.113.86', ahora(), true);
      await new Promise((listo) => setTimeout(listo, 0));
    }
    expect(await espera).toBe(45_000);
    expect(fallos.clientesEnVuelo()).toBe(0);
  });
});

describe('keyless /v1/rutas (finding 5)', () => {
  const ruta = (i: number) => `/v1/rutas?desde=A${i}&hasta=B${i}`;

  it('plans at most 10 routes a minute per client and refuses the 11th pair', async () => {
    const app = armar();
    for (let i = 0; i < 10; i++) {
      expect((await app.request(ruta(i), desde('198.51.100.40'))).status).not.toBe(429);
    }
    const res = await app.request(ruta(10), desde('198.51.100.40'));
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('45');
    expect((await app.request(ruta(0), desde('198.51.100.41'))).status).not.toBe(429);
    expect((await app.request('/v1/precios', desde('198.51.100.40'))).status).toBe(200);
  });

  it('counts an IPv6 /64 as one client', async () => {
    const app = armar();
    for (let i = 1; i <= 10; i++) {
      expect((await app.request(ruta(i), desde(`2001:db8:9:9::${i}`))).status).not.toBe(429);
    }
    expect((await app.request(ruta(11), desde('2001:db8:9:9::b'))).status).toBe(429);
  });

  it('leaves a key holder on its key limits', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: 60 });
    const app = armar({ llaves });
    for (let i = 0; i < 15; i++) {
      const res = await app.request(
        ruta(i),
        desde('198.51.100.42', { Authorization: `Bearer ${llave}` }),
      );
      expect(res.status).not.toBe(429);
    }
  });

  it('keeps other keyless routes on the 30 a minute bucket', async () => {
    const app = armar();
    for (let i = 0; i < 30; i++) {
      expect((await app.request('/v1/precios', desde('198.51.100.43'))).status).toBe(200);
    }
    expect((await app.request('/v1/precios', desde('198.51.100.43'))).status).toBe(429);
  });
});
