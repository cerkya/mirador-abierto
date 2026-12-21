import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { conFilas, fila } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import {
  AHORA,
  datosEstacion,
  datosRadio,
  type LlamadaOtp,
  otpFalso,
  patron,
  type RespuestaOtp,
} from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appCon(responder: (llamada: LlamadaOtp) => RespuestaOtp, extra: Partial<AppDeps> = {}) {
  const otp = otpFalso(responder);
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
    paraderos: conFilas([fila(), fila({ tipo: 'troncal', codigo: '07103', nombre: 'Av. Chile' })]),
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
    now: () => reloj.ahora,
    ...extra,
  });
  return { app, otp, reloj };
}

const ZONAL = '/v1/paraderos/zonal-005A13/salidas';
const TRONCAL = '/v1/paraderos/troncal-07103/salidas';

describe('GET /v1/paraderos/:id/salidas', () => {
  it('groups departures by route and destination, with the last stop as headsign', async () => {
    const { app, otp } = appCon(() => ({
      body: datosRadio([
        {
          distance: 12,
          code: '005A13_TM',
          patrones: [
            patron(
              'B28',
              ['Cancerología', 'Calle 80', 'Portal Norte'],
              ['2026-12-02T15:20:00Z', '2026-12-02T15:05:00Z'],
            ),
            patron('B28', ['Cancerología', 'Calle 80', 'Portal Norte'], ['2026-12-02T15:35:00Z']),
            patron('G11', ['Cancerología', 'Cra 7'], ['2026-12-02T15:10:00Z'], {
              headsign: 'Usme',
              color: 'ff0000',
            }),
          ],
        },
      ]),
    }));
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fuente: 'horario',
      generado: AHORA.toISOString(),
      rutas: [
        {
          ruta: 'B28',
          hacia: 'Portal Norte',
          salidas: [
            '2026-12-02T15:05:00.000Z',
            '2026-12-02T15:20:00.000Z',
            '2026-12-02T15:35:00.000Z',
          ],
        },
        { ruta: 'G11', color: 'ff0000', hacia: 'Usme', salidas: ['2026-12-02T15:10:00.000Z'] },
      ],
    });
    expect(otp.llamadas[0]?.url).toBe('http://otp.test:8080/otp/gtfs/v1');
  });

  it('asks OTP for the next 90 minutes and drops anything outside that window', async () => {
    const { app, otp } = appCon(() => ({
      body: datosRadio([
        {
          distance: 5,
          code: '005A13_TM',
          patrones: [
            patron(
              'B28',
              ['A', 'Portal Norte'],
              [
                '2026-12-02T14:59:00Z',
                '2026-12-02T15:00:00Z',
                '2026-12-02T16:30:00Z',
                '2026-12-02T16:31:00Z',
              ],
            ),
          ],
        },
      ]),
    }));
    const res = await app.request(ZONAL);
    const cuerpo = await res.json();
    expect(cuerpo.rutas[0].salidas).toEqual([
      '2026-12-02T15:00:00.000Z',
      '2026-12-02T16:30:00.000Z',
    ]);
    expect(otp.llamadas[0]?.variables).toMatchObject({
      desde: AHORA.getTime() / 1000,
      rango: 5400,
    });
  });

  it('matches a zonal stop by its GTFS stop_code with the _TM suffix, else the nearest stop within 60 m', async () => {
    const porCodigo = appCon(() => ({
      body: datosRadio([
        {
          distance: 8,
          code: '999A99_TM',
          patrones: [patron('X1', ['a', 'Otra'], ['2026-12-02T15:10:00Z'])],
        },
        {
          distance: 40,
          code: '005A13_TM',
          patrones: [patron('B28', ['a', 'Norte'], ['2026-12-02T15:11:00Z'])],
        },
      ]),
    }));
    const a = await (await porCodigo.app.request(ZONAL)).json();
    expect(a.rutas.map((r: { ruta: string }) => r.ruta)).toEqual(['B28']);
    expect(porCodigo.otp.llamadas[0]?.variables).toMatchObject({
      lat: 4.588804,
      lon: -74.084053,
      radio: 60,
    });

    const porCercania = appCon(() => ({
      body: datosRadio([
        {
          distance: 30,
          code: '111A11_TM',
          patrones: [patron('X1', ['a', 'Lejos'], ['2026-12-02T15:10:00Z'])],
        },
        {
          distance: 9,
          code: '222B22_TM',
          patrones: [patron('B28', ['a', 'Cerca'], ['2026-12-02T15:11:00Z'])],
        },
      ]),
    }));
    const b = await (await porCercania.app.request(ZONAL)).json();
    expect(b.rutas.map((r: { hacia: string }) => r.hacia)).toEqual(['Cerca']);
  });

  it('reads a troncal station by its GTFS station id with the leading zeros stripped, across its platforms', async () => {
    const { app, otp } = appCon(() => ({
      body: datosEstacion([
        { stoptimesForPatterns: [patron('H27', ['a', 'Portal Norte'], ['2026-12-02T15:04:00Z'])] },
        { stoptimesForPatterns: [patron('H27', ['a', 'Portal Norte'], ['2026-12-02T15:09:00Z'])] },
      ]),
    }));
    const res = await app.request(TRONCAL);
    expect((await res.json()).rutas).toEqual([
      {
        ruta: 'H27',
        hacia: 'Portal Norte',
        salidas: ['2026-12-02T15:04:00.000Z', '2026-12-02T15:09:00.000Z'],
      },
    ]);
    expect(otp.llamadas[0]?.variables).toMatchObject({ id: 'tm:7103' });
  });

  it('falls back to the nearest stop by radius when the station id is unknown to OTP', async () => {
    const { app, otp } = appCon((llamada) =>
      llamada.query.includes('station(')
        ? { body: datosEstacion(null) }
        : {
            body: datosRadio([
              {
                distance: 20,
                code: 'B096',
                patrones: [patron('H27', ['a', 'Sur'], ['2026-12-02T15:06:00Z'])],
              },
            ]),
          },
    );
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.rutas[0].hacia).toBe('Sur');
    expect(otp.llamadas).toHaveLength(2);
  });

  it('falls back to the nearest stop by radius when OTP knows the station with no stops', async () => {
    const { app, otp } = appCon((llamada) =>
      llamada.query.includes('station(')
        ? { body: datosEstacion([]) }
        : {
            body: datosRadio([
              {
                distance: 20,
                code: 'B096',
                patrones: [patron('H27', ['a', 'Sur'], ['2026-12-02T15:06:00Z'])],
              },
            ]),
          },
    );
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.rutas[0].hacia).toBe('Sur');
    expect(otp.llamadas).toHaveLength(2);
  });

  it('answers 503 salidas_unavailable when OTP is unreachable, or answers an error', async () => {
    for (const falla of [
      new Error('connect ECONNREFUSED'),
      { status: 500, body: {} },
      { body: { errors: [{ message: 'boom' }] } },
    ] satisfies RespuestaOtp[]) {
      const { app } = appCon(() => falla);
      const res = await app.request(ZONAL);
      expect(res.status).toBe(503);
      expect(await res.json()).toEqual({ error: 'salidas_unavailable' });
    }
    const sinOtp = appCon(() => ({ body: {} }), { otp: undefined });
    expect((await sinOtp.app.request(ZONAL)).status).toBe(503);
  });

  it('answers 404 for a stop the catalog does not have, without asking OTP', async () => {
    const { app, otp } = appCon(() => ({ body: {} }));
    const res = await app.request('/v1/paraderos/zonal-NOEXISTE/salidas');
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'paradero_no_encontrado' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it('caches a stop for 60 seconds and asks OTP again after that', async () => {
    const { app, otp, reloj } = appCon(() => ({
      body: datosRadio([
        {
          distance: 5,
          code: '005A13_TM',
          patrones: [patron('B28', ['a', 'Norte'], ['2026-12-02T15:30:00Z'])],
        },
      ]),
    }));
    await app.request(ZONAL);
    reloj.ahora = new Date(AHORA.getTime() + 59_000);
    await app.request(ZONAL);
    expect(otp.llamadas).toHaveLength(1);
    reloj.ahora = new Date(AHORA.getTime() + 61_000);
    await app.request(ZONAL);
    expect(otp.llamadas).toHaveLength(2);
  });

  it('keeps GET /v1/paraderos answering as before', async () => {
    const { app } = appCon(() => ({ body: {} }));
    const res = await app.request('/v1/paraderos');
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
  });
});
