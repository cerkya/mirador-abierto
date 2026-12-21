import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { type AlertaFalsa, alerta, patronConAlertas, periodo } from './novedades-fakes.js';
import { sinObras } from './obras-fakes.js';
import { conFilas, fila } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import {
  datosEstacion,
  datosRadio,
  type LlamadaOtp,
  otpFalso,
  type RespuestaOtp,
} from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const AHORA = new Date('2026-12-14T15:00:00Z');
const en = (ms: number) => new Date(AHORA.getTime() + ms).toISOString();
const ZONAL = '/v1/paraderos/zonal-395A00/novedades';
const TRONCAL = '/v1/paraderos/troncal-09122/novedades';
const VIGENTE = [periodo(en(-60_000), en(3_600_000))];
const SELECCION_DE_ENTIDADES = 'entities { ... on StopOnRoute { route { shortName } } }';

function appCon(responder: (llamada: LlamadaOtp) => RespuestaOtp) {
  const otp = otpFalso(responder);
  const app = createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: conFilas([
      fila({ codigo: '395A00', nombre: 'Calle 72 - Kr 11' }),
      fila({ tipo: 'troncal', codigo: '09122', nombre: 'Calle 72', direccion: null }),
    ]),
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
    now: () => AHORA,
  });
  return { app, otp };
}

const paradaEnRuta = (ruta: string | null) => ({ route: { shortName: ruta } });
const entidadDeOtroTipo = {};

function conEntidades(base: AlertaFalsa, entities: unknown[] | null) {
  return { ...base, entities };
}

function zonal(...patrones: ReturnType<typeof patronConAlertas>[]) {
  return () => ({ body: datosRadio([{ distance: 3, code: '395A00_TM', patrones }]) });
}

async function rutasDe(res: Response): Promise<string[][]> {
  return (await res.json()).novedades.map((n: { rutas: string[] }) => n.rutas);
}

describe('GET /v1/paraderos/:id/novedades, routes of stop-on-route alerts', () => {
  it('names the route once when the feed lists it at this stop and at another, under every pattern', async () => {
    const desvio = conEntidades(alerta('229883', { activityPeriods: VIGENTE }), [
      paradaEnRuta('H317'),
      paradaEnRuta('H317'),
    ]);
    const { app } = appCon(
      zonal(
        patronConAlertas('H317', { parada: [desvio] }),
        patronConAlertas('B28', { parada: [desvio] }),
      ),
    );
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect((await res.json()).novedades).toEqual([
      {
        titulo: 'Novedad 229883',
        efecto: 'DETOUR',
        rutas: ['H317'],
        desde: en(-60_000),
        hasta: en(3_600_000),
      },
    ]);
  });

  it('keeps the alert but names no route that does not serve the stop', async () => {
    const ajena = conEntidades(alerta('ajena', { activityPeriods: VIGENTE }), [
      paradaEnRuta('Z99'),
    ]);
    const { app } = appCon(
      zonal(patronConAlertas('H317', { parada: [ajena] }), patronConAlertas('B28')),
    );
    expect(await rutasDe(await app.request(ZONAL))).toEqual([[]]);
  });

  it('keeps only the serving routes of an alert on several routes, sorted, once each', async () => {
    const varias = conEntidades(alerta('varias', { activityPeriods: VIGENTE }), [
      paradaEnRuta('H317'),
      paradaEnRuta('Z99'),
      paradaEnRuta('B28'),
      paradaEnRuta('H317'),
      entidadDeOtroTipo,
    ]);
    const { app } = appCon(
      zonal(patronConAlertas('H317', { parada: [varias] }), patronConAlertas('B28')),
    );
    expect(await rutasDe(await app.request(ZONAL))).toEqual([['B28', 'H317']]);
  });

  it('answers 200 with no routes when OTP could not resolve the entities', async () => {
    for (const entities of [
      null,
      [],
      [null, entidadDeOtroTipo, { route: null }, paradaEnRuta(null), paradaEnRuta('   ')],
    ]) {
      const rara = conEntidades(alerta('rara', { activityPeriods: VIGENTE }), entities);
      const { app } = appCon(zonal(patronConAlertas('H317', { parada: [rara] })));
      const res = await app.request(ZONAL);
      expect(res.status).toBe(200);
      expect(await rutasDe(res)).toEqual([[]]);
    }
  });

  it('names only the route of a platform alert on a troncal station, and none for a station alert', async () => {
    const vagon = conEntidades(alerta('vagon', { activityPeriods: VIGENTE }), [
      paradaEnRuta('D20'),
    ]);
    const cierre = conEntidades(
      alerta('cierre', { activityPeriods: [periodo(en(-120_000), null)] }),
      [entidadDeOtroTipo],
    );
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [patronConAlertas('D20', { parada: [vagon], estacion: [cierre] })],
        },
        { stoptimesForPatterns: [patronConAlertas('C15', { estacion: [cierre] })] },
      ]),
    }));
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(
      cuerpo.novedades.map((n: { titulo: string; rutas: string[] }) => [n.titulo, n.rutas]),
    ).toEqual([
      ['Novedad vagon', ['D20']],
      ['Novedad cierre', []],
    ]);
  });

  it('merges one alert id seen on the stop for one route and on another route into one item', async () => {
    const enParada = conEntidades(alerta('misma', { activityPeriods: VIGENTE }), [
      paradaEnRuta('H317'),
    ]);
    const { app } = appCon(
      zonal(
        patronConAlertas('H317', { parada: [enParada] }),
        patronConAlertas('B28', {
          parada: [enParada],
          deRuta: [alerta('misma', { activityPeriods: VIGENTE })],
        }),
      ),
    );
    expect(await rutasDe(await app.request(ZONAL))).toEqual([['B28', 'H317']]);
  });

  it('lists no stop-on-route alert that is over or has not started', async () => {
    const vencida = conEntidades(
      alerta('vencida', { activityPeriods: [periodo(en(-3_600_000), en(0))] }),
      [paradaEnRuta('H317')],
    );
    const futura = conEntidades(alerta('futura', { activityPeriods: [periodo(en(1), null)] }), [
      paradaEnRuta('H317'),
    ]);
    const { app } = appCon(zonal(patronConAlertas('H317', { parada: [vencida, futura] })));
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect((await res.json()).novedades).toEqual([]);
  });

  it('answers only news fields, never the entities OTP sent', async () => {
    const desvio = conEntidades(alerta('desvio', { activityPeriods: VIGENTE }), [
      { __typename: 'StopOnRoute', route: { shortName: 'H317' }, stop: { gtfsId: 'tm:52365' } },
    ]);
    const { app } = appCon(zonal(patronConAlertas('H317', { parada: [desvio] })));
    const texto = await (await app.request(ZONAL)).text();
    for (const novedad of JSON.parse(texto).novedades)
      for (const campo of Object.keys(novedad))
        expect(['titulo', 'detalle', 'efecto', 'rutas', 'desde', 'hasta']).toContain(campo);
    for (const interno of ['entities', '__typename', 'StopOnRoute', 'shortName', 'tm:52365'])
      expect(texto).not.toContain(interno);
  });

  it('asks OTP for the route of stop-on-route entities in each of its three alert selections', async () => {
    const { app, otp } = appCon((llamada) =>
      llamada.query.includes('station(')
        ? { body: datosEstacion([{ stoptimesForPatterns: [patronConAlertas('D20')] }]) }
        : {
            body: datosRadio([
              { distance: 3, code: '395A00_TM', patrones: [patronConAlertas('H317')] },
            ]),
          },
    );
    await app.request(TRONCAL);
    await app.request(ZONAL);
    expect(otp.llamadas).toHaveLength(2);
    for (const { query } of otp.llamadas) {
      expect(query.split(SELECCION_DE_ENTIDADES)).toHaveLength(4);
      expect(query).toContain('alerts(types: [STOP, STOP_ON_ROUTES])');
      expect(query.split('{')).toHaveLength(query.split('}').length);
    }
  });
});
