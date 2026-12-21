import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { horaOtp, patronVivo } from './llegadas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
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

const AHORA = new Date('2026-12-14T14:43:25.900Z');
const SEGUNDO = new Date('2026-12-14T14:43:25.000Z');
const TRONCAL = '/v1/paraderos/troncal-09122/llegadas';
const ZONAL = '/v1/paraderos/zonal-395A00/llegadas';
const PRIVADOS = ['trip', 'vehicle', 'plate', 'label', 'tripShortName', 'realtimeState'];

function en(segundos: number): string {
  return new Date(SEGUNDO.getTime() + segundos * 1000).toISOString();
}

function otpEnEspera(responder: (llamada: LlamadaOtp) => RespuestaOtp) {
  const llamadas: LlamadaOtp[] = [];
  const pendientes: (() => void)[] = [];
  const fetchEnEspera: typeof fetch = async (input, init) => {
    const cuerpo = JSON.parse(String(init?.body));
    const llamada = { url: String(input), query: cuerpo.query, variables: cuerpo.variables ?? {} };
    llamadas.push(llamada);
    await new Promise<void>((soltar) => pendientes.push(soltar));
    const respuesta = responder(llamada);
    if (respuesta instanceof Error) throw respuesta;
    return new Response(JSON.stringify(respuesta.body), {
      status: respuesta.status ?? 200,
      headers: { 'content-type': 'application/json' },
    });
  };
  function soltar() {
    for (const s of pendientes.splice(0)) s();
  }
  return { fetch: fetchEnEspera, llamadas, soltar };
}

type Opciones = { retener?: boolean; extra?: Partial<AppDeps> };

function appCon(responder: (llamada: LlamadaOtp) => RespuestaOtp, opciones: Opciones = {}) {
  const otp = opciones.retener ? otpEnEspera(responder) : { ...otpFalso(responder), soltar() {} };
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
      fila({ codigo: '111B11', nombre: 'Otro' }),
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

function estacion(patrones: unknown[]) {
  return datosEstacion([{ stoptimesForPatterns: patrones }]);
}

function unaLlegada(segundos: number) {
  return estacion([patronVivo('C15', 'Portal Suba', [horaOtp(en(segundos))])]);
}

const rechazos: unknown[] = [];
const alRechazar = (razon: unknown) => rechazos.push(razon);

beforeEach(() => {
  rechazos.length = 0;
  process.on('unhandledRejection', alRechazar);
});

afterEach(() => {
  process.off('unhandledRejection', alRechazar);
});

describe('GET /v1/paraderos/:id/llegadas limits', () => {
  it('drops a stop time marked real time without an arrival, or without the mark', async () => {
    const sinLlegada = { ...horaOtp(en(120)), realtimeArrival: null };
    const sinMarca = { ...horaOtp(en(180)), realtime: null };
    const horario = horaOtp(en(200), { realtime: false });
    const patron = {
      ...patronVivo('C15', 'Portal Suba', []),
      stoptimes: [sinLlegada, sinMarca, horario, horaOtp(en(240))],
    };
    const { app } = appCon(() => ({ body: estacion([patron]) }));

    const cuerpo = await (await app.request(TRONCAL)).json();

    expect(cuerpo.llegadas).toEqual([
      { ruta: 'C15', hacia: 'Portal Suba', minutos: 4, llega: en(240) },
    ]);
  });

  it('rounds minutes to the nearest from the second of generado and keeps 0 s to 90 min', async () => {
    const { app } = appCon(() => ({
      body: estacion([
        patronVivo('A', 'x', [horaOtp(en(0))]),
        patronVivo('B', 'x', [horaOtp(en(29))]),
        patronVivo('C', 'x', [horaOtp(en(30))]),
        patronVivo('D', 'x', [horaOtp(en(89))]),
        patronVivo('E', 'x', [horaOtp(en(90))]),
        patronVivo('F', 'x', [horaOtp(en(5370))]),
        patronVivo('G', 'x', [horaOtp(en(5400))]),
        patronVivo('H', 'x', [horaOtp(en(5401))]),
        patronVivo('I', 'x', [horaOtp(en(-1))]),
      ]),
    }));

    const cuerpo = await (await app.request(TRONCAL)).json();

    expect(cuerpo.generado).toBe(AHORA.toISOString());
    expect(
      cuerpo.llegadas.map((l: { ruta: string; minutos: number }) => [l.ruta, l.minutos]),
    ).toEqual([
      ['A', 0],
      ['B', 0],
      ['C', 1],
      ['D', 1],
      ['E', 2],
      ['F', 90],
      ['G', 90],
    ]);
  });

  it('lists an arrival once when two platforms report the same route, destination and second', async () => {
    const { app } = appCon(() => ({
      body: datosEstacion([
        { stoptimesForPatterns: [patronVivo('C15', 'Portal Suba', [horaOtp(en(300))])] },
        {
          stoptimesForPatterns: [
            patronVivo('C15', 'Portal Suba', [horaOtp(en(300)), horaOtp(en(301))]),
          ],
        },
        { stoptimesForPatterns: [patronVivo('C15', 'Portal Norte', [horaOtp(en(300))])] },
      ]),
    }));

    const cuerpo = await (await app.request(TRONCAL)).json();

    expect(
      cuerpo.llegadas.map((l: { hacia: string; llega: string }) => [l.hacia, l.llega]),
    ).toEqual([
      ['Portal Suba', en(300)],
      ['Portal Norte', en(300)],
      ['Portal Suba', en(301)],
    ]);
  });

  it('sorts ties by route, keeps the 10 soonest and skips patterns without route or destination', async () => {
    const horas = Array.from({ length: 12 }, (_, i) => horaOtp(en(60 * (12 - i))));
    const sinDestino = {
      pattern: { headsign: null, route: { shortName: 'Q1', color: null }, stops: [] },
      stoptimes: [horaOtp(en(2))],
    };
    const { app } = appCon(() => ({
      body: estacion([
        patronVivo('Z9', 'Sur', horas),
        patronVivo('A1', 'Norte', [horaOtp(en(60))]),
        patronVivo('', 'Sin ruta', [horaOtp(en(1))]),
        sinDestino,
      ]),
    }));

    const cuerpo = await (await app.request(TRONCAL)).json();

    expect(
      cuerpo.llegadas.map((l: { ruta: string; minutos: number }) => `${l.ruta}:${l.minutos}`),
    ).toEqual(['A1:1', 'Z9:1', 'Z9:2', 'Z9:3', 'Z9:4', 'Z9:5', 'Z9:6', 'Z9:7', 'Z9:8', 'Z9:9']);
  });

  it('falls back to the radius when OTP does not know the troncal station, as /salidas does', async () => {
    const sinHijas: { stoptimesForPatterns: unknown[] }[] = [];
    for (const hijas of [null, sinHijas]) {
      const { app, otp } = appCon((llamada) =>
        llamada.query.includes('station(')
          ? { body: datosEstacion(hijas) }
          : {
              body: datosRadio([
                {
                  distance: 20,
                  code: 'B096',
                  patrones: [patronVivo('H27', 'Sur', [horaOtp(en(360))])],
                },
              ]),
            },
      );

      const res = await app.request(TRONCAL);

      expect(res.status).toBe(200);
      expect((await res.json()).llegadas).toEqual([
        { ruta: 'H27', hacia: 'Sur', minutos: 6, llega: en(360) },
      ]);
      expect(otp.llamadas.map((l) => l.query.includes('station('))).toEqual([true, false]);
      expect(otp.llamadas[1]?.variables).toMatchObject({
        radio: 60,
        rango: 5400,
        n: 10,
        desde: SEGUNDO.getTime() / 1000,
      });
    }
  });

  it('answers 200 with an empty list when no GTFS stop is within the radius', async () => {
    const { app } = appCon(() => ({ body: datosRadio([]) }));

    const res = await app.request(ZONAL);

    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=20');
    expect(await res.json()).toEqual({
      fuente: 'en_vivo',
      generado: AHORA.toISOString(),
      llegadas: [],
    });
  });

  it('answers only fuente, generado and llegadas and asks OTP for no trip or vehicle field', async () => {
    const { app, otp } = appCon((llamada) =>
      llamada.query.includes('station(') ? { body: unaLlegada(60) } : { body: datosRadio([]) },
    );

    const cuerpo = await (await app.request(TRONCAL)).json();
    await app.request(ZONAL);

    expect(Object.keys(cuerpo).sort()).toEqual(['fuente', 'generado', 'llegadas']);
    expect(Object.keys(cuerpo.llegadas[0]).sort()).toEqual(['hacia', 'llega', 'minutos', 'ruta']);
    expect(otp.llamadas).toHaveLength(2);
    for (const llamada of otp.llamadas)
      for (const campo of PRIVADOS) expect(llamada.query).not.toContain(campo);
  });

  it('answers 404 for an unknown stop even without OTP, and 503 when the catalogue cannot be read', async () => {
    const sinOtp = appCon(() => ({ body: {} }), { extra: { otp: undefined } });
    const desconocido = await sinOtp.app.request('/v1/paraderos/zonal-NOEXISTE/llegadas');
    expect(desconocido.status).toBe(404);
    expect(await desconocido.json()).toEqual({ error: 'paradero_no_encontrado' });

    const caida = appCon(() => ({ body: {} }), {
      extra: {
        paraderos: {
          version: async () => {
            throw new Error('db down');
          },
          filas: async () => [],
        },
      },
    });
    const res = await caida.app.request(TRONCAL);
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'llegadas_unavailable' });
    expect(caida.otp.llamadas).toHaveLength(0);
  });

  it('keeps the answer until 20 s after generado and asks again at exactly 20 s', async () => {
    const { app, otp, reloj } = appCon(() => ({ body: unaLlegada(600) }));
    await app.request(TRONCAL);

    reloj.ahora = new Date(AHORA.getTime() + 19_999);
    expect((await (await app.request(TRONCAL)).json()).generado).toBe(AHORA.toISOString());
    expect(otp.llamadas).toHaveLength(1);

    reloj.ahora = new Date(AHORA.getTime() + 20_000);
    expect((await (await app.request(TRONCAL)).json()).generado).toBe(reloj.ahora.toISOString());
    expect(otp.llamadas).toHaveLength(2);
  });

  it('keeps one answer per stop and shares none with /salidas', async () => {
    const { app, otp } = appCon((llamada) =>
      llamada.query.includes('station(')
        ? { body: unaLlegada(600) }
        : {
            body: datosRadio([
              {
                distance: 5,
                code: 'OTRO_TM',
                patrones: [patronVivo('B28', 'Norte', [horaOtp(en(60))])],
              },
            ]),
          },
    );

    await app.request(TRONCAL);
    await app.request(ZONAL);
    await app.request('/v1/paraderos/zonal-111B11/llegadas');
    await app.request('/v1/paraderos/troncal-09122/salidas');
    await app.request(TRONCAL);
    await app.request(ZONAL);

    expect(otp.llamadas).toHaveLength(4);
    expect(otp.llamadas[3]?.query).not.toContain('realtime');
  });

  it('shares one failing OTP query between simultaneous requests and does not keep the failure', async () => {
    let falla = true;
    const { app, otp } = appCon(
      () => (falla ? new Error('connect ECONNREFUSED') : { body: unaLlegada(60) }),
      { retener: true },
    );

    const juntas = [app.request(TRONCAL), app.request(TRONCAL), app.request(TRONCAL)];
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(1));
    otp.soltar();
    const respuestas = await Promise.all(juntas);

    expect(respuestas.map((r) => r.status)).toEqual([503, 503, 503]);
    for (const r of respuestas) expect(await r.json()).toEqual({ error: 'llegadas_unavailable' });
    expect(otp.llamadas).toHaveLength(1);

    falla = false;
    const despues = [app.request(TRONCAL), app.request(TRONCAL)];
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(2));
    otp.soltar();
    expect((await Promise.all(despues)).map((r) => r.status)).toEqual([200, 200]);
    expect((await app.request(TRONCAL)).status).toBe(200);
    expect(otp.llamadas).toHaveLength(2);

    await new Promise((listo) => setTimeout(listo, 20));
    expect(rechazos).toEqual([]);
  });

  it('shares the two-step troncal fallback between simultaneous requests, one per stop', async () => {
    const { app, otp } = appCon(
      (llamada) =>
        llamada.query.includes('station(')
          ? { body: datosEstacion(null) }
          : {
              body: datosRadio([
                {
                  distance: 5,
                  code: '395A00_TM',
                  patrones: [patronVivo('B28', 'Norte', [horaOtp(en(60))])],
                },
              ]),
            },
      { retener: true },
    );

    const juntas = [
      app.request(TRONCAL),
      app.request(TRONCAL),
      app.request(ZONAL),
      app.request(ZONAL),
    ];
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(2));
    otp.soltar();
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(3));
    otp.soltar();

    expect((await Promise.all(juntas)).map((r) => r.status)).toEqual([200, 200, 200, 200]);
    expect(otp.llamadas).toHaveLength(3);
    await new Promise((listo) => setTimeout(listo, 20));
    expect(rechazos).toEqual([]);
  });

  it('answers 503 without Cache-Control when OTP fails after the kept answer expires', async () => {
    let falla = false;
    const { app, otp, reloj } = appCon(() =>
      falla ? { status: 500, body: {} } : { body: unaLlegada(600) },
    );
    expect((await app.request(TRONCAL)).status).toBe(200);

    falla = true;
    reloj.ahora = new Date(AHORA.getTime() + 19_000);
    expect((await app.request(TRONCAL)).status).toBe(200);
    reloj.ahora = new Date(AHORA.getTime() + 21_000);
    const caida = await app.request(TRONCAL);
    expect(caida.status).toBe(503);
    expect(caida.headers.get('cache-control')).toBeNull();

    falla = false;
    expect((await app.request(TRONCAL)).status).toBe(200);
    expect(otp.llamadas).toHaveLength(3);
  });
});
