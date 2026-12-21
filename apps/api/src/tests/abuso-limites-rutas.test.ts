import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { generarLlave } from '../llaves/llave.js';
import type { OtpClient } from '../otp/client.js';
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
import { sinWifi } from './wifi-fakes.js';

const MINUTO = Date.parse('2026-12-21T13:00:00Z');
const IP = '198.51.100.50';
const PAR = 'desde=troncal-07103&hasta=troncal-02000';
const RUTA = `/v1/rutas?${PAR}`;
const CATALOGO = conFilas([
  fila({ tipo: 'troncal', codigo: '07103', nombre: 'Av. Chile', latitud: 4.66, longitud: -74.06 }),
  fila({
    tipo: 'troncal',
    codigo: '02000',
    nombre: 'Portal Norte',
    latitud: 4.75,
    longitud: -74.04,
  }),
]);

type Peticion = { ruta: string; method?: string; headers?: Record<string, string> };

const conTitulo = (peticiones: Peticion[]) =>
  peticiones.map(
    (p) =>
      [
        `${p.method ?? 'GET'} ${p.ruta} ${JSON.stringify(Object.keys(p.headers ?? {}))}`,
        p,
      ] as const,
  );

/** Spellings that reach the route planner: each one must spend the same bucket. */
const LLEGAN: Peticion[] = [
  { ruta: RUTA },
  { ruta: `/v1/ruta%73?${PAR}` },
  { ruta: `/v1/%72utas?${PAR}` },
  { ruta: `/%761/rutas?${PAR}` },
  { ruta: `/v1/./rutas?${PAR}` },
  { ruta: `/v1/x/../rutas?${PAR}` },
  { ruta: `/v1/x/%2e%2e/rutas?${PAR}` },
  { ruta: `/v1\\rutas?${PAR}` },
  { ruta: `/v1/ru\ttas?${PAR}` },
  { ruta: `/v1/rutas?x=1&${PAR}` },
  { ruta: `${RUTA}#f` },
  { ruta: '/v1/rutas?desde=troncal-02000&hasta=troncal-07103' },
  { ruta: RUTA, method: 'HEAD' },
  { ruta: RUTA, headers: { 'X-Forwarded-For': '203.0.113.9', 'X-Real-IP': '203.0.113.9' } },
  { ruta: RUTA, headers: { 'CF-Connecting-IP': `::ffff:${IP}` } },
];

/** Spellings and methods that match no route: 404 without a plan. */
const NO_EXISTEN: Peticion[] = [
  { ruta: `/v1/rutas/?${PAR}` },
  { ruta: `/v1//rutas?${PAR}` },
  { ruta: `//v1/rutas?${PAR}` },
  { ruta: `/v1/RUTAS?${PAR}` },
  { ruta: `/v1/rutas%2F?${PAR}` },
  { ruta: `/v1/rutas;x?${PAR}` },
  { ruta: `/v1/rutas%00?${PAR}` },
  { ruta: `/v1/rutas.json?${PAR}` },
  { ruta: RUTA, method: 'POST' },
  { ruta: RUTA, method: 'POST', headers: { 'X-HTTP-Method-Override': 'GET' } },
];

/** A key that is sent but not accepted is refused before the route, and spends nothing. */
const LLAVES_RECHAZADAS: Peticion[] = [
  { ruta: RUTA, headers: { Authorization: '' } },
  { ruta: RUTA, headers: { Authorization: 'Bearer' } },
  { ruta: RUTA, headers: { Authorization: 'Basic abc' } },
  { ruta: RUTA, headers: { Authorization: `Bearer ${generarLlave().llave}` } },
  { ruta: `${RUTA}&api_key=x` },
];

function preparar() {
  const reloj = { ahora: MINUTO + 15_000 };
  const planes = { pedidos: 0 };
  const otp: OtpClient = {
    async consultar<T>(query: string): Promise<T> {
      if (query.includes('planConnection')) {
        planes.pedidos += 1;
        throw new Error('no plan');
      }
      return { station: null, stopsByRadius: { edges: [] } } as T;
    },
  };
  const llaves = llavesFalsas();
  const deps: AppDeps = {
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: CATALOGO,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    otp,
    llaves,
    anonimosPorMinuto: 10_000,
    now: () => new Date(reloj.ahora),
  };
  const app = createApp(deps);
  const pedir = async ({ ruta, method = 'GET', headers = {} }: Peticion) => {
    const res = await app.request(`http://localhost${ruta}`, {
      method,
      headers: { 'CF-Connecting-IP': IP, ...headers },
    });
    return res.status;
  };
  return { pedir, planes, reloj };
}

describe('keyless /v1/rutas under other spellings (finding 5)', () => {
  it.each(conTitulo(LLEGAN))('counts %s in the same bucket', async (_titulo, peticion) => {
    const { pedir, planes } = preparar();
    for (let i = 0; i < 10; i++) expect(await pedir(peticion)).toBe(503);
    expect(planes.pedidos).toBe(10);
    expect(await pedir({ ruta: RUTA })).toBe(429);
    expect(await pedir(peticion)).toBe(429);
    expect(planes.pedidos).toBe(10);
  });

  it('asks for 10 plans a minute at most for one client, whatever the spelling, method or header', async () => {
    const { pedir, planes, reloj } = preparar();
    const todas = [...LLEGAN, ...NO_EXISTEN, ...LLAVES_RECHAZADAS];
    const estados = new Set<number>();
    for (let vuelta = 0; vuelta < 4; vuelta++) {
      for (const peticion of vuelta % 2 === 0 ? todas : [...todas].reverse()) {
        estados.add(await pedir(peticion));
      }
    }
    expect(planes.pedidos).toBe(10);
    expect([...estados].sort()).toEqual([401, 404, 429, 503]);

    reloj.ahora += 60_000;
    expect(await pedir({ ruta: RUTA })).toBe(503);
    expect(planes.pedidos).toBe(11);
  });

  it.each(conTitulo(NO_EXISTEN))('answers 404 without a plan to %s', async (_titulo, peticion) => {
    const { pedir, planes } = preparar();
    expect(await pedir(peticion)).toBe(404);
    for (let i = 0; i < 10; i++) await pedir({ ruta: RUTA });
    expect(await pedir(peticion)).toBe(404);
    expect(planes.pedidos).toBe(10);
  });

  it.each(
    conTitulo(LLAVES_RECHAZADAS),
  )('answers 401 without a plan or a charge to %s', async (_titulo, peticion) => {
    const { pedir, planes } = preparar();
    for (let i = 0; i < 10; i++) expect(await pedir(peticion)).toBe(401);
    expect(planes.pedidos).toBe(0);
    for (let i = 0; i < 10; i++) expect(await pedir({ ruta: RUTA })).toBe(503);
    expect(await pedir({ ruta: RUTA })).toBe(429);
    expect(planes.pedidos).toBe(10);
  });
});
