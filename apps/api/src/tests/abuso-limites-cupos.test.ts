import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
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
const IP = '203.0.113.70';
const tick = (ms: number) => new Promise((listo) => setTimeout(listo, ms));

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

function preparar(extra: Partial<AppDeps> = {}) {
  const llaves = llavesFalsas();
  const { llave } = llaves.emitir();
  const buscar = llaves.buscar;
  const cola: (() => void)[] = [];
  const estado = { modo: 'diferir' as 'diferir' | 'directo' | 'lanza' | 'rechaza', iniciadas: 0 };
  llaves.buscar = (hash) => {
    estado.iniciadas += 1;
    if (estado.modo === 'lanza') throw new Error('sync');
    if (estado.modo === 'rechaza') return Promise.reject(new Error('async'));
    if (estado.modo === 'directo') return buscar(hash);
    return new Promise((ok, mal) => cola.push(() => buscar(hash).then(ok, mal)));
  };
  const app = armar({ llaves, ...extra });
  const pedir = () =>
    app.request('/v1/precios', {
      headers: { 'CF-Connecting-IP': IP, Authorization: `Bearer ${llave}` },
    });
  const soltar = () => {
    estado.modo = 'directo';
    for (const resolver of cola.splice(0)) resolver();
  };
  const diezArrancan = async () => {
    estado.modo = 'diferir';
    estado.iniciadas = 0;
    const rafaga = Array.from({ length: 10 }, pedir);
    await tick(20);
    const iniciadas = estado.iniciadas;
    soltar();
    await Promise.all(rafaga);
    return iniciadas;
  };
  return { estado, pedir, soltar, diezArrancan };
}

describe('in-flight lookup slots (finding 6)', () => {
  it('frees the slot when a lookup throws or rejects', async () => {
    const { estado, pedir, diezArrancan } = preparar();
    for (const modo of ['lanza', 'rechaza'] as const) {
      estado.modo = modo;
      const respuestas = await Promise.all(Array.from({ length: 25 }, pedir));
      expect(respuestas.map((r) => r.status)).toEqual(Array(25).fill(503));
    }
    expect(await diezArrancan()).toBe(10);
  });

  it('answers 429 with Retry-After: 1 after waiting 1 s for a slot and keeps the slots usable', async () => {
    const { estado, pedir, soltar, diezArrancan } = preparar();
    const enVuelo = Array.from({ length: 10 }, pedir);
    const tarde = await Promise.all(Array.from({ length: 3 }, pedir));
    expect(tarde.map((r) => [r.status, r.headers.get('Retry-After')])).toEqual(
      Array(3).fill([429, '1']),
    );
    expect(estado.iniciadas).toBe(10);
    soltar();
    expect((await Promise.all(enVuelo)).map((r) => r.status)).toEqual(Array(10).fill(200));
    expect(await diezArrancan()).toBe(10);
  });

  it('counts lookups still running when the minute changes', async () => {
    const reloj = { t: MINUTO + 59_900 };
    const { estado, pedir, soltar } = preparar({ now: () => new Date(reloj.t) });
    const viejas = Array.from({ length: 10 }, pedir);
    await tick(20);
    reloj.t = MINUTO + 60_100;
    const nueva = pedir();
    await tick(20);
    expect(estado.iniciadas).toBe(10);
    soltar();
    const respuestas = await Promise.all([...viejas, nueva]);
    expect(respuestas.map((r) => r.status)).toEqual(Array(11).fill(200));
  });

  it('runs at most 10 lookups at once for 20 concurrent calls with a valid key from one address and serves them all', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const buscar = llaves.buscar;
    let enCurso = 0;
    let maximo = 0;
    llaves.buscar = async (hash) => {
      enCurso += 1;
      maximo = Math.max(maximo, enCurso);
      await tick(50);
      enCurso -= 1;
      return buscar(hash);
    };
    const app = armar({ llaves });
    const respuestas = await Promise.all(
      Array.from({ length: 20 }, () =>
        app.request('/v1/precios', {
          headers: { 'CF-Connecting-IP': IP, Authorization: `Bearer ${llave}` },
        }),
      ),
    );
    expect(respuestas.map((r) => r.status)).toEqual(Array(20).fill(200));
    expect(maximo).toBe(10);
  });
});
