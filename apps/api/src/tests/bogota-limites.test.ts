import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { patronConBuses, vehiculo } from './buses-fakes.js';
import { conCiclorrutas, filaCiclorruta } from './ciclorrutas-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { alerta, patronConAlertas, periodo } from './novedades-fakes.js';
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
const NOVEDADES = '/v1/paraderos/troncal-09122/novedades';
const BUSES = '/v1/paraderos/troncal-09122/buses';

function appCon(responder: (llamada: LlamadaOtp) => RespuestaOtp, extra: Partial<AppDeps> = {}) {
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
    ...extra,
  });
  return { app, otp };
}

const estacion =
  (...patrones: unknown[]) =>
  () => ({ body: datosEstacion([{ stoptimesForPatterns: patrones }]) });

describe('GET /v1/paraderos/:id/novedades at its limits', () => {
  it('reads desde and hasta from the period in force, to the millisecond and with offsets', async () => {
    const { app } = appCon(
      estacion(
        patronConAlertas('D20', {
          parada: [
            alerta('termina-ahora', { activityPeriods: [periodo(en(-3_600_000), en(0))] }),
            alerta('vencida-un-ms', { activityPeriods: [periodo(null, en(-1))] }),
            alerta('futura-un-ms', { activityPeriods: [periodo(en(1), null)] }),
            alerta('segundo-periodo', {
              activityPeriods: [
                periodo(en(-7_200_000), en(-3_600_000)),
                periodo(en(-600_000), en(600_000)),
              ],
            }),
            alerta('con-offset', {
              activityPeriods: [periodo('2026-12-14T09:30:00-05:00', '2026-12-14T10:00:01-05:00')],
            }),
            alerta('solo-fin', { activityPeriods: [periodo(null, en(1))] }),
          ],
        }),
      ),
    );
    expect((await (await app.request(NOVEDADES)).json()).novedades).toEqual([
      {
        titulo: 'Novedad segundo-periodo',
        efecto: 'DETOUR',
        rutas: [],
        desde: en(-600_000),
        hasta: en(600_000),
      },
      {
        titulo: 'Novedad con-offset',
        efecto: 'DETOUR',
        rutas: [],
        desde: '2026-12-14T14:30:00.000Z',
        hasta: '2026-12-14T15:00:01.000Z',
      },
      { titulo: 'Novedad solo-fin', efecto: 'DETOUR', rutas: [], hasta: en(1) },
    ]);
  });

  it('names the route of an alert OTP holds for this stop on one route', async () => {
    const desvio = {
      ...alerta('desvio-h317', {
        alertHeaderText: 'TM02 Verbena',
        activityPeriods: [periodo(en(-60_000), en(3_600_000))],
      }),
      entities: [
        { __typename: 'StopOnRoute', route: { shortName: 'H317' }, stop: { gtfsId: 'tm:395A00' } },
      ],
    };
    const { app } = appCon(() => ({
      body: datosRadio([
        {
          distance: 3,
          code: '395A00_TM',
          patrones: [patronConAlertas('H317', { parada: [desvio] }), patronConAlertas('B28')],
        },
      ]),
    }));
    const res = await app.request('/v1/paraderos/zonal-395A00/novedades');
    expect((await res.json()).novedades).toEqual([
      {
        titulo: 'TM02 Verbena',
        efecto: 'DETOUR',
        rutas: ['H317'],
        desde: en(-60_000),
        hasta: en(3_600_000),
      },
    ]);
  });
});

describe('GET /v1/paraderos/:id/buses at its limits', () => {
  const visto = { lastUpdate: '2026-12-14T09:59:20-05:00' };
  const paradas = ['tm:A', 'tm:B', 'tm:AQUI'];

  it('matches the route code exactly and never sends it to OTP', async () => {
    const { app, otp } = appCon(
      estacion(patronConBuses('D20', paradas, 2, [vehiculo(1, 1, { parada: 'tm:A', ...visto })])),
    );
    for (const ruta of ['d20', 'D2', 'D200', '*', 'D20,C15']) {
      const res = await app.request(`${BUSES}?ruta=${ruta}`);
      expect(res.status).toBe(200);
      expect((await res.json()).buses).toEqual([]);
    }
    expect((await (await app.request(`${BUSES}?ruta=D20`)).json()).buses).toHaveLength(1);
    expect(otp.llamadas).toHaveLength(1);
    expect(JSON.stringify(otp.llamadas[0]?.variables)).not.toMatch(/D20|ruta/i);
  });

  it('asks OTP for no vehicle, plate or trip field and answers none, whatever OTP sends', async () => {
    const sucio = {
      ...vehiculo(4.6, -74.07, { parada: 'tm:A', id: 'tm:VEH-777', ...visto }),
      label: 'PLACA-XYZ123',
      trip: { gtfsId: 'tm:VIAJE-555', tripShortName: 'S10473' },
    };
    const { app, otp } = appCon(
      estacion(patronConBuses('D20', paradas, 2, [sucio], 'tm:PATRON-9')),
    );
    const texto = await (await app.request(`${BUSES}?ruta=D20`)).text();
    expect(JSON.parse(texto).buses).toEqual([
      { lat: 4.6, lon: -74.07, paradas: 2, actualizado: '2026-12-14T14:59:20.000Z' },
    ]);
    for (const dato of ['VEH-777', 'PLACA', 'VIAJE-555', 'S10473', 'PATRON-9', 'tm:A', 'AQUI'])
      expect(texto).not.toContain(dato);
    const query = otp.llamadas[0]?.query ?? '';
    expect(query).not.toMatch(/vehicleId|label|licensePlate|tripShortName/);
    expect(query).not.toMatch(/vehiclePositions\s*\{[^}]*\btrip\b/);
  });
});

describe('GET /v1/ciclorrutas at its limits', () => {
  it('answers the same whole file whatever the query says, and 304 for every matching If-None-Match', async () => {
    const ciclorrutas = conCiclorrutas([
      filaCiclorruta('b', [
        [-74.05, 4.6],
        [-74.04, 4.61],
      ]),
      filaCiclorruta('a', [
        [-74.07, 4.6],
        [-74.06, 4.61],
      ]),
    ]);
    const { app } = appCon(() => ({ body: {} }), { ciclorrutas });
    const res = await app.request('/v1/ciclorrutas');
    const etag = res.headers.get('etag') ?? '';
    expect(etag).toMatch(/^W\/"[0-9a-f]{32}"$/);
    for (const cabecera of [etag, etag.replace(/^W\//, ''), `"otro", ${etag}`, '*']) {
      const r = await app.request('/v1/ciclorrutas', { headers: { 'If-None-Match': cabecera } });
      expect(r.status).toBe(304);
      expect(await r.text()).toBe('');
    }
    const conLugar = await app.request(
      '/v1/ciclorrutas?lat=4.6&lon=-74.07&radio=2000&bbox=1,2,3,4',
    );
    expect(conLugar.status).toBe(200);
    expect(conLugar.headers.get('etag')).toBe(etag);
    const cuerpo = JSON.parse(gunzipSync(Buffer.from(await conLugar.arrayBuffer())).toString());
    expect(cuerpo.ciclorrutas.map((c: { id: string }) => c.id)).toEqual(['a', 'b']);
  });
});
