import { describe, expect, it, vi } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { horaOtp, otpRetenido, patronVivo } from './llegadas-fakes.js';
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

const AHORA = new Date('2026-12-14T14:43:25Z');
const TRONCAL = '/v1/paraderos/troncal-09122/llegadas';
const ZONAL = '/v1/paraderos/zonal-395A00/llegadas';

function en(minutos: number, segundos = 0): string {
  return new Date(AHORA.getTime() + minutos * 60_000 + segundos * 1000).toISOString();
}

const ESTACION = datosEstacion([
  { stoptimesForPatterns: [patronVivo('C15', 'Portal Suba', [horaOtp(en(9))])] },
  {
    stoptimesForPatterns: [
      patronVivo('D20', 'Museo del Oro', [horaOtp(en(2)), horaOtp(en(4), { realtime: false })]),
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

async function rutas(res: Response): Promise<string[]> {
  return (await res.json()).llegadas.map((l: { ruta: string }) => l.ruta);
}

describe('GET /v1/paraderos/:id/llegadas', () => {
  it('reads a troncal station and its platforms from OTP and answers only real-time stop times', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=20');
    expect(await res.json()).toEqual({
      fuente: 'en_vivo',
      generado: AHORA.toISOString(),
      llegadas: [
        { ruta: 'D20', hacia: 'Museo del Oro', minutos: 2, llega: en(2) },
        { ruta: 'C15', hacia: 'Portal Suba', minutos: 9, llega: en(9) },
      ],
    });
    expect(otp.llamadas).toHaveLength(1);
    expect(otp.llamadas[0]?.url).toBe('http://otp.test:8080/otp/gtfs/v1');
    expect(otp.llamadas[0]?.query).toContain('station(');
    expect(otp.llamadas[0]?.query).toMatch(/realtime\b/);
    expect(otp.llamadas[0]?.query).toContain('realtimeArrival');
    expect(otp.llamadas[0]?.query).not.toContain('trip');
    expect(otp.llamadas[0]?.variables).toMatchObject({
      id: 'tm:9122',
      desde: AHORA.getTime() / 1000,
      rango: 5400,
    });
  });

  it('names the destination by the last stop when the pattern has no headsign', async () => {
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronVivo('H27', 'Portal Norte', [horaOtp(en(3))], { headsign: false }),
          ],
        },
      ]),
    }));
    expect((await (await app.request(TRONCAL)).json()).llegadas).toEqual([
      { ruta: 'H27', hacia: 'Portal Norte', minutos: 3, llega: en(3) },
    ]);
  });

  it('matches a zonal stop by its _TM code within 60 m', async () => {
    const { app, otp } = appCon(() => ({
      body: datosRadio([
        {
          distance: 5,
          code: '999Z99_TM',
          patrones: [patronVivo('X1', 'Otra', [horaOtp(en(1))])],
        },
        {
          distance: 40,
          code: '395A00_TM',
          patrones: [patronVivo('B28', 'Portal Norte', [horaOtp(en(6))])],
        },
      ]),
    }));
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect(await rutas(res)).toEqual(['B28']);
    expect(otp.llamadas).toHaveLength(1);
    expect(otp.llamadas[0]?.query).toContain('stopsByRadius(');
    expect(otp.llamadas[0]?.variables).toMatchObject({ radio: 60 });
  });

  it('falls back to the nearest stop within 60 m when no stop has the _TM code, as /salidas does', async () => {
    const { app } = appCon(() => ({
      body: datosRadio([
        {
          distance: 30,
          code: '111A11_TM',
          patrones: [patronVivo('X1', 'Lejos', [horaOtp(en(1))])],
        },
        {
          distance: 9,
          code: '222B22_TM',
          patrones: [patronVivo('B28', 'Cerca', [horaOtp(en(2))])],
        },
      ]),
    }));
    expect(await rutas(await app.request(ZONAL))).toEqual(['B28']);
  });

  it('answers 200 with an empty list when OTP has only timetable stop times', async () => {
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronVivo('C15', 'Portal Suba', [
              horaOtp(en(2), { realtime: false }),
              horaOtp(en(5), { realtime: false }),
            ]),
          ],
        },
      ]),
    }));
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fuente: 'en_vivo',
      generado: AHORA.toISOString(),
      llegadas: [],
    });
  });

  it('keeps only arrivals from now to 90 minutes ahead', async () => {
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronVivo('A1', 'Antes', [horaOtp(en(0, -1))]),
            patronVivo('A2', 'Ahora', [horaOtp(en(0))]),
            patronVivo('A3', 'Borde', [horaOtp(en(90))]),
            patronVivo('A4', 'Tarde', [horaOtp(en(90, 1))]),
          ],
        },
      ]),
    }));
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.llegadas).toEqual([
      { ruta: 'A2', hacia: 'Ahora', minutos: 0, llega: en(0) },
      { ruta: 'A3', hacia: 'Borde', minutos: 90, llega: en(90) },
    ]);
  });

  it('sorts by arrival time across platforms and answers at most 10', async () => {
    const horas = Array.from({ length: 12 }, (_, i) => ({ ruta: `R${i}`, minutos: 12 - i }));
    const { app } = appCon(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: horas
            .slice(0, 6)
            .map((h) => patronVivo(h.ruta, 'Norte', [horaOtp(en(h.minutos))])),
        },
        {
          stoptimesForPatterns: horas
            .slice(6)
            .map((h) => patronVivo(h.ruta, 'Sur', [horaOtp(en(h.minutos))])),
        },
      ]),
    }));
    expect(await rutas(await app.request(TRONCAL))).toEqual([
      'R11',
      'R10',
      'R9',
      'R8',
      'R7',
      'R6',
      'R5',
      'R4',
      'R3',
      'R2',
    ]);
  });

  it('answers only route, destination, minutes and time, never trip ids or vehicle data', async () => {
    const { app } = appCon(() => ({ body: ESTACION }));
    const texto = await (await app.request(TRONCAL)).text();
    for (const llegada of JSON.parse(texto).llegadas)
      expect(Object.keys(llegada).sort()).toEqual(['hacia', 'llega', 'minutos', 'ruta']);
    for (const secreto of ['TTC160720', 'S10473', 'GUW897', '44473', '14053', 'UPDATED'])
      expect(texto).not.toContain(secreto);
  });

  it('shares one answer per stop for 20 seconds and asks OTP again after that', async () => {
    const { app, otp, reloj } = appCon(() => ({ body: ESTACION }));
    await app.request(TRONCAL);
    reloj.ahora = new Date(AHORA.getTime() + 19_000);
    const guardada = await app.request(TRONCAL);
    expect((await guardada.json()).generado).toBe(AHORA.toISOString());
    expect(otp.llamadas).toHaveLength(1);
    reloj.ahora = new Date(AHORA.getTime() + 21_000);
    const nueva = await app.request(TRONCAL);
    expect((await nueva.json()).generado).toBe(reloj.ahora.toISOString());
    expect(otp.llamadas).toHaveLength(2);
  });

  it('sends one OTP query for simultaneous requests for one stop', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }), { retener: true });
    const a = app.request(TRONCAL);
    const b = app.request(TRONCAL);
    await vi.waitFor(() => expect(otp.llamadas).toHaveLength(1));
    otp.soltar();
    const [ra, rb] = await Promise.all([a, b]);
    expect([ra.status, rb.status]).toEqual([200, 200]);
    expect(await ra.json()).toEqual(await rb.json());
    expect(otp.llamadas).toHaveLength(1);
  });

  it('answers 503 llegadas_unavailable without OTP, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }), { extra: { otp: undefined } });
    for (const ruta of [TRONCAL, ZONAL]) {
      const res = await app.request(ruta);
      expect(res.status).toBe(503);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(await res.json()).toEqual({ error: 'llegadas_unavailable' });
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
      expect(await res.json()).toEqual({ error: 'llegadas_unavailable' });
      await app.request(TRONCAL);
      expect(otp.llamadas).toHaveLength(2);
    }
  });

  it('answers 404 for a stop the catalogue does not have, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/zonal-NOEXISTE/llegadas');
    expect(res.status).toBe(404);
    expect(res.headers.get('cache-control')).toBeNull();
    expect(await res.json()).toEqual({ error: 'paradero_no_encontrado' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it('keeps GET /v1/paraderos/:id/salidas on the timetable, without real-time fields', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/troncal-09122/salidas');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fuente: 'horario',
      generado: AHORA.toISOString(),
      rutas: [
        { ruta: 'D20', hacia: 'Museo del Oro', salidas: [en(0), en(2)] },
        { ruta: 'C15', hacia: 'Portal Suba', salidas: [en(7)] },
      ],
    });
    expect(otp.llamadas[0]?.query).not.toContain('realtime');
    expect(otp.llamadas[0]?.variables).toMatchObject({ id: 'tm:9122', n: 8 });
  });
});
