import { describe, expect, it } from 'vitest';
import type { AireDeps } from '../aire/types.js';
import { createApp } from '../app.js';
import { sinActivas } from './activas-fakes.js';
import { AHORA, conRmcab, estacionRmcab, sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(aire: AireDeps, reloj: { ahora: Date } = { ahora: AHORA }) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    now: () => reloj.ahora,
  });
}

async function pedir(app: ReturnType<typeof appWith>) {
  const res = await app.request('/v1/aire');
  return { res, json: await res.json() };
}

async function estaciones(lista: unknown[]) {
  const { json } = await pedir(appWith(conRmcab(lista)));
  return json.estaciones;
}

describe('GET /v1/aire', () => {
  it('answers every station with its latest hourly PM2.5, the ICA and the source', async () => {
    const { res, json } = await pedir(appWith(conRmcab([estacionRmcab(9, '38,3')])));
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=600');
    expect(json).toEqual({
      fuente: {
        nombre: 'Red de Monitoreo de Calidad del Aire de Bogotá (RMCAB)',
        entidad: 'Secretaría Distrital de Ambiente',
        url: 'https://rmcab.ambientebogota.gov.co/',
      },
      contaminante: 'PM2.5',
      periodo: 'ultima-hora',
      estaciones: [
        {
          id: 'rmcab-9',
          nombre: 'Estacion 9',
          lat: 4.62505,
          lon: -74.161333,
          pm25: 38.3,
          hora: '2026-11-30T19:00:00-05:00',
          ica: 101,
          categoria: 'danina-grupos-sensibles',
        },
      ],
    });
  });

  it.each([
    ['0', 0, 'buena'],
    ['12,4', 50, 'buena'],
    ['12,5', 51, 'aceptable'],
    ['37', 100, 'aceptable'],
    ['37,5', 101, 'danina-grupos-sensibles'],
    ['55', 150, 'danina-grupos-sensibles'],
    ['56', 151, 'danina'],
    ['150', 200, 'danina'],
    ['151', 201, 'muy-danina'],
    ['250', 300, 'muy-danina'],
    ['251', 301, 'peligrosa'],
    ['500', 500, 'peligrosa'],
    ['612', 500, 'peligrosa'],
  ])('reads %s µg/m³ as ICA %d (%s) with the Resolución 2254 de 2017 breakpoints', async (valor, ica, categoria) => {
    const [e] = await estaciones([estacionRmcab(1, valor)]);
    expect(e.ica).toBe(ica);
    expect(e.categoria).toBe(categoria);
  });

  it('interpolates the index inside a band', async () => {
    const [e] = await estaciones([estacionRmcab(1, '25')]);
    expect(e.ica).toBe(76);
  });

  it.each([
    ['no PM2.5 monitor', estacionRmcab(1, null)],
    ['an empty value', estacionRmcab(1, '')],
    ['a value that is not a number', estacionRmcab(1, 'NoData')],
    ['a negative value', estacionRmcab(1, '-3')],
    ['an inactive station', estacionRmcab(1, '10', { Active: 0 })],
    ['impossible coordinates', estacionRmcab(1, '10', { latitude: 'x' })],
    ['a reading older than three hours', estacionRmcab(1, '10', {}, '2026-11-30 16:00')],
    ['a reading from the future', estacionRmcab(1, '10', {}, '2026-11-30 21:00')],
    ['an unreadable hour', estacionRmcab(1, '10', {}, '30-11-2026 19:00')],
  ])('leaves out a station with %s', async (_caso, estacion) => {
    expect(await estaciones([estacion, estacionRmcab(2, '10')])).toHaveLength(1);
  });

  it('keeps a reading exactly three hours old', async () => {
    const [e] = await estaciones([estacionRmcab(1, '10', {}, '2026-11-30 16:20')]);
    expect(e.hora).toBe('2026-11-30T16:20:00-05:00');
  });

  it('lists the stations by id and ignores entries that are not stations', async () => {
    const out = await estaciones([estacionRmcab(13, '4,2'), null, 'x', estacionRmcab(1, '4')]);
    expect(out.map((e: { id: string }) => e.id)).toEqual(['rmcab-1', 'rmcab-13']);
  });

  it('asks RMCAB at most once every ten minutes', async () => {
    const reloj = { ahora: AHORA };
    const rmcab = conRmcab([estacionRmcab(1, '4')], [estacionRmcab(1, '60')]);
    const app = appWith(rmcab, reloj);
    await Promise.all([pedir(app), pedir(app)]);
    reloj.ahora = new Date(AHORA.getTime() + 9 * 60_000);
    expect((await pedir(app)).json.estaciones[0].pm25).toBe(4);
    expect(rmcab.llamadas).toBe(1);
    reloj.ahora = new Date(AHORA.getTime() + 11 * 60_000);
    expect((await pedir(app)).json.estaciones[0].pm25).toBe(60);
    expect(rmcab.llamadas).toBe(2);
  });

  it('serves the last good readings when RMCAB fails, while they are recent', async () => {
    const reloj = { ahora: AHORA };
    const app = appWith(conRmcab([estacionRmcab(1, '4')], new Error('caído')), reloj);
    await pedir(app);
    reloj.ahora = new Date(AHORA.getTime() + 20 * 60_000);
    const { res, json } = await pedir(app);
    expect(res.status).toBe(200);
    expect(json.estaciones[0].pm25).toBe(4);
    reloj.ahora = new Date('2026-11-30T22:30:00-05:00');
    expect((await pedir(app)).res.status).toBe(503);
  });

  it('answers 503 when RMCAB fails and there is nothing to serve', async () => {
    const { res, json } = await pedir(appWith(sinAire));
    expect(res.status).toBe(503);
    expect(json).toEqual({ error: 'aire_unavailable' });
  });

  it.each([
    ['not a list', { error: 'x' }],
    ['no usable station', [estacionRmcab(1, null)]],
  ])('answers 503 when RMCAB answers %s', async (_caso, cuerpo) => {
    expect((await pedir(appWith(conRmcab(cuerpo)))).res.status).toBe(503);
  });
});
