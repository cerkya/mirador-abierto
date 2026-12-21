import { describe, expect, it, vi } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { patronConBuses, vehiculo } from './buses-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { horaOtp, otpRetenido, patronVivo } from './llegadas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { alerta, patronConAlertas } from './novedades-fakes.js';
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

const AHORA = new Date('2026-12-14T14:43:25Z');
const TRONCAL = '/v1/paraderos/troncal-09122/buses?ruta=D20';
const ZONAL = '/v1/paraderos/zonal-395A00/buses?ruta=B28';

const D20 = ['tm:A', 'tm:B', 'tm:C', 'tm:9122C', 'tm:E'];
const ACTUALIZADO = '2026-12-14T14:42:50.000Z';

const ESTACION = datosEstacion([
  {
    stoptimesForPatterns: [
      patronConBuses('D20', D20, 3, [
        vehiculo(4.62, -74.07, { parada: 'tm:A', id: 'tm:1' }),
        vehiculo(4.65, -74.06, { parada: 'tm:9122C', estado: 'STOPPED_AT', id: 'tm:2' }),
        vehiculo(4.66, -74.05, { parada: 'tm:E', id: 'tm:3' }),
        vehiculo(4.64, -74.06, { parada: 'tm:C', estado: 'INCOMING_AT', id: 'tm:4' }),
      ]),
    ],
  },
  {
    stoptimesForPatterns: [
      patronConBuses('C15', ['tm:X', 'tm:9122A'], 1, [vehiculo(4.7, -74.1, { parada: 'tm:X' })]),
    ],
  },
]);

type Opciones = { retener?: boolean; extra?: Partial<AppDeps> };

function appCon(responder: (llamada: LlamadaOtp) => RespuestaOtp, opciones: Opciones = {}) {
  const otp = opciones.retener ? otpRetenido(responder) : { ...otpFalso(responder), soltar() {} };
  const reloj = { ahora: AHORA };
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
    now: () => reloj.ahora,
    ...opciones.extra,
  });
  return { app, otp, reloj };
}

function conPatrones(...patrones: ReturnType<typeof patronConBuses>[]) {
  return () => ({ body: datosEstacion([{ stoptimesForPatterns: patrones }]) });
}

describe('GET /v1/paraderos/:id/buses', () => {
  it("lists the route's buses still heading to the stop, nearest first, with the stops left", async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=20');
    expect(await res.json()).toEqual({
      generado: AHORA.toISOString(),
      buses: [
        { lat: 4.65, lon: -74.06, paradas: 0, actualizado: ACTUALIZADO },
        { lat: 4.64, lon: -74.06, paradas: 1, actualizado: ACTUALIZADO },
        { lat: 4.62, lon: -74.07, paradas: 3, actualizado: ACTUALIZADO },
      ],
    });
    expect(otp.llamadas).toHaveLength(1);
    expect(otp.llamadas[0]?.url).toBe('http://otp.test:8080/otp/gtfs/v1');
    const query = otp.llamadas[0]?.query ?? '';
    expect(query).toContain('station(');
    expect(query).toContain('vehiclePositions');
    expect(query).toContain('stopRelationship');
    expect(query).toContain('stopPositionInPattern');
    expect(otp.llamadas[0]?.variables).toMatchObject({
      id: 'tm:9122',
      desde: AHORA.getTime() / 1000,
      n: 1,
    });
  });

  it('counts 0 stops for a bus heading to, arriving at or standing at the stop', async () => {
    for (const estado of ['IN_TRANSIT_TO', 'INCOMING_AT', 'STOPPED_AT'] as const) {
      const { app } = appCon(
        conPatrones(
          patronConBuses('D20', D20, 3, [vehiculo(1, 2, { parada: 'tm:9122C', estado })]),
        ),
      );
      expect((await (await app.request(TRONCAL)).json()).buses).toEqual([
        { lat: 1, lon: 2, paradas: 0, actualizado: ACTUALIZADO },
      ]);
    }
  });

  it('drops a bus past the stop and keeps, without stops left, one whose next stop is unknown', async () => {
    const { app } = appCon(
      conPatrones(
        patronConBuses('D20', D20, 3, [
          vehiculo(1, 1, { parada: 'tm:E', estado: 'STOPPED_AT' }),
          vehiculo(2, 2),
          vehiculo(3, 3, { parada: 'tm:OTRA' }),
          vehiculo(4, 4, { parada: 'tm:B' }),
        ]),
      ),
    );
    expect((await (await app.request(TRONCAL)).json()).buses).toEqual([
      { lat: 4, lon: 4, paradas: 2, actualizado: ACTUALIZADO },
      { lat: 2, lon: 2, actualizado: ACTUALIZADO },
      { lat: 3, lon: 3, actualizado: ACTUALIZADO },
    ]);
  });

  it('skips a bus with no position or no time', async () => {
    const { app } = appCon(
      conPatrones(
        patronConBuses('D20', D20, 3, [
          vehiculo(null, -74, { parada: 'tm:A' }),
          vehiculo(4.6, null, { parada: 'tm:A' }),
          vehiculo(4.6, -74, { parada: 'tm:A', lastUpdate: null }),
          vehiculo(4.6, -74, { parada: 'tm:A', lastUpdate: 'nunca' }),
          vehiculo(4.7, -74.1, { parada: 'tm:B' }),
        ]),
      ),
    );
    expect((await (await app.request(TRONCAL)).json()).buses).toEqual([
      { lat: 4.7, lon: -74.1, paradas: 2, actualizado: ACTUALIZADO },
    ]);
  });

  it('reads a pattern once when it comes through several stop times or platforms', async () => {
    const patron = patronConBuses('D20', D20, 3, [vehiculo(1, 2, { parada: 'tm:C' })]);
    const { app } = appCon(() => ({
      body: datosEstacion([
        { stoptimesForPatterns: [patron, patron] },
        { stoptimesForPatterns: [patron] },
      ]),
    }));
    expect((await (await app.request(TRONCAL)).json()).buses).toEqual([
      { lat: 1, lon: 2, paradas: 1, actualizado: ACTUALIZADO },
    ]);
  });

  it('matches the route code ignoring spaces around it', async () => {
    const { app } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/troncal-09122/buses?ruta=%20C15%20');
    expect((await res.json()).buses).toEqual([
      { lat: 4.7, lon: -74.1, paradas: 1, actualizado: ACTUALIZADO },
    ]);
  });

  it('answers only positions, stops left and time, never vehicle, label, plate or trip ids', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const texto = await (await app.request(TRONCAL)).text();
    for (const bus of JSON.parse(texto).buses)
      for (const campo of Object.keys(bus))
        expect(['lat', 'lon', 'paradas', 'actualizado']).toContain(campo);
    for (const secreto of ['tm:1', 'tm:2', 'GUW897', 'TTC160720', 'tm:D20:0:01', 'tm:9122C'])
      expect(texto).not.toContain(secreto);
    const query = otp.llamadas[0]?.query ?? '';
    for (const campo of ['vehicleId', 'label', 'trip { gtfsId', 'tripShortName'])
      expect(query).not.toContain(campo);
  });

  it('matches a zonal stop by its _TM code within 60 m, as /salidas does', async () => {
    const { app, otp } = appCon(() => ({
      body: datosRadio([
        {
          distance: 5,
          code: '999Z99_TM',
          patrones: [
            patronConBuses('B28', ['tm:Q', 'tm:Z'], 1, [vehiculo(9, 9, { parada: 'tm:Q' })]),
          ],
        },
        {
          distance: 40,
          code: '395A00_TM',
          patrones: [
            patronConBuses('B28', ['tm:P', 'tm:395A00'], 1, [
              vehiculo(4.6, -74, { parada: 'tm:P' }),
            ]),
          ],
        },
      ]),
    }));
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect((await res.json()).buses).toEqual([
      { lat: 4.6, lon: -74, paradas: 1, actualizado: ACTUALIZADO },
    ]);
    expect(otp.llamadas[0]?.query).toContain('stopsByRadius(');
    expect(otp.llamadas[0]?.variables).toMatchObject({ radio: 60 });
  });

  it('answers 200 with an empty list when the route has no bus heading there', async () => {
    const { app } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/troncal-09122/buses?ruta=K86');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ generado: AHORA.toISOString(), buses: [] });
  });

  it('answers 400 ruta_invalida without a route, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    for (const ruta of [
      '/v1/paraderos/troncal-09122/buses',
      '/v1/paraderos/troncal-09122/buses?ruta=',
      '/v1/paraderos/troncal-09122/buses?ruta=%20',
    ]) {
      const res = await app.request(ruta);
      expect(res.status).toBe(400);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(await res.json()).toEqual({ error: 'ruta_invalida' });
    }
    expect(otp.llamadas).toHaveLength(0);
  });

  it('shares one OTP answer per stop for 20 seconds across routes and asks again after that', async () => {
    const { app, otp, reloj } = appCon(() => ({ body: ESTACION }));
    await app.request(TRONCAL);
    reloj.ahora = new Date(AHORA.getTime() + 19_000);
    const guardada = await app.request('/v1/paraderos/troncal-09122/buses?ruta=C15');
    expect(await guardada.json()).toEqual({
      generado: AHORA.toISOString(),
      buses: [{ lat: 4.7, lon: -74.1, paradas: 1, actualizado: ACTUALIZADO }],
    });
    expect(otp.llamadas).toHaveLength(1);
    reloj.ahora = new Date(AHORA.getTime() + 21_000);
    const nueva = await app.request(TRONCAL);
    expect((await nueva.json()).generado).toBe(reloj.ahora.toISOString());
    expect(otp.llamadas).toHaveLength(2);
  });

  it('sends one OTP query for simultaneous requests for one stop', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }), { retener: true });
    const a = app.request(TRONCAL);
    const b = app.request('/v1/paraderos/troncal-09122/buses?ruta=C15');
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(1));
    otp.soltar();
    const [ra, rb] = await Promise.all([a, b]);
    expect([ra.status, rb.status]).toEqual([200, 200]);
    expect((await ra.json()).buses).toHaveLength(3);
    expect((await rb.json()).buses).toHaveLength(1);
    expect(otp.llamadas).toHaveLength(1);
  });

  it('answers 503 buses_unavailable without OTP, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }), { extra: { otp: undefined } });
    for (const ruta of [TRONCAL, ZONAL]) {
      const res = await app.request(ruta);
      expect(res.status).toBe(503);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(await res.json()).toEqual({ error: 'buses_unavailable' });
    }
    expect(otp.llamadas).toHaveLength(0);
  });

  it('answers 503 when OTP is unreachable or answers an error, and does not keep the failure', async () => {
    for (const falla of [
      new Error('connect ECONNREFUSED'),
      { status: 500, body: {} },
      { body: { errors: [{ message: 'boom' }] } },
    ] satisfies RespuestaOtp[]) {
      const { app, otp } = appCon(() => falla);
      const res = await app.request(TRONCAL);
      expect(res.status).toBe(503);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(await res.json()).toEqual({ error: 'buses_unavailable' });
      await app.request(TRONCAL);
      expect(otp.llamadas).toHaveLength(2);
    }
  });

  it('answers 404 for a stop the catalogue does not have, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/zonal-NOEXISTE/buses?ruta=D20');
    expect(res.status).toBe(404);
    expect(res.headers.get('cache-control')).toBeNull();
    expect(await res.json()).toEqual({ error: 'paradero_no_encontrado' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it('keeps /llegadas, /novedades and /salidas answering as before', async () => {
    const llega = new Date(AHORA.getTime() + 120_000).toISOString();
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            {
              ...patronVivo('D20', 'Museo del Oro', []),
              stoptimes: [
                {
                  ...horaOtp(llega),
                  ...patronConAlertas('D20', { parada: [alerta('a')] }).stoptimes[0],
                },
              ],
            },
          ],
        },
      ]),
    }));
    const llegadas = await app.request('/v1/paraderos/troncal-09122/llegadas');
    expect(llegadas.status).toBe(200);
    expect(llegadas.headers.get('cache-control')).toBe('public, max-age=20');
    expect((await llegadas.json()).llegadas).toEqual([
      { ruta: 'D20', hacia: 'Museo del Oro', minutos: 2, llega },
    ]);
    const novedades = await app.request('/v1/paraderos/troncal-09122/novedades');
    expect(novedades.status).toBe(200);
    expect(novedades.headers.get('cache-control')).toBe('public, max-age=60');
    expect((await novedades.json()).novedades).toEqual([
      { titulo: 'Novedad a', efecto: 'DETOUR', rutas: [] },
    ]);
    const salidas = await app.request('/v1/paraderos/troncal-09122/salidas');
    expect(salidas.status).toBe(200);
    expect((await salidas.json()).fuente).toBe('horario');
  });
});
