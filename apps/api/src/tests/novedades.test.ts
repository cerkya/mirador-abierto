import { describe, expect, it, vi } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { horaOtp, otpRetenido, patronVivo } from './llegadas-fakes.js';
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

const AHORA = new Date('2026-12-14T14:43:25Z');
const TRONCAL = '/v1/paraderos/troncal-09122/novedades';
const ZONAL = '/v1/paraderos/zonal-395A00/novedades';

const CIERRE = alerta('cierre', {
  alertHeaderText: 'Estación Calle 72 cerrada',
  alertDescriptionText: 'Por obras, la estación Calle 72 está cerrada hasta las 6 p. m.',
  alertEffect: 'NO_SERVICE',
  activityPeriods: [periodo('2026-12-14T08:00:00-05:00', '2026-12-14T18:00:00-05:00')],
});
const VAGON = alerta('vagon', {
  alertHeaderText: 'Vagón 2 sin servicio',
  alertEffect: 'STOP_MOVED',
  activityPeriods: [periodo('2026-12-14T07:00:00-05:00', null)],
});
const DESVIO = alerta('desvio', {
  alertHeaderText: 'Desvío de la ruta D20',
  alertDescriptionText: 'La D20 no para en Calle 72 hoy.',
  alertEffect: 'DETOUR',
  activityPeriods: [periodo('2026-12-14T09:00:00-05:00', null)],
});

const ESTACION = datosEstacion([
  {
    stoptimesForPatterns: [
      patronConAlertas('D20', { parada: [VAGON], estacion: [CIERRE], deRuta: [DESVIO] }),
    ],
  },
  { stoptimesForPatterns: [patronConAlertas('C15', { estacion: [CIERRE], deRuta: [DESVIO] })] },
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

function conAlertas(...patrones: ReturnType<typeof patronConAlertas>[]) {
  return () => ({ body: datosEstacion([{ stoptimesForPatterns: patrones }]) });
}

async function titulos(res: Response): Promise<string[]> {
  return (await res.json()).novedades.map((n: { titulo: string }) => n.titulo);
}

describe('GET /v1/paraderos/:id/novedades', () => {
  it('gathers the alerts of a troncal station, its platforms and the routes serving it, once each', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=60');
    expect(await res.json()).toEqual({
      generado: AHORA.toISOString(),
      novedades: [
        {
          titulo: 'Desvío de la ruta D20',
          detalle: 'La D20 no para en Calle 72 hoy.',
          efecto: 'DETOUR',
          rutas: ['C15', 'D20'],
          desde: '2026-12-14T14:00:00.000Z',
        },
        {
          titulo: 'Estación Calle 72 cerrada',
          detalle: 'Por obras, la estación Calle 72 está cerrada hasta las 6 p. m.',
          efecto: 'NO_SERVICE',
          rutas: [],
          desde: '2026-12-14T13:00:00.000Z',
          hasta: '2026-12-14T23:00:00.000Z',
        },
        {
          titulo: 'Vagón 2 sin servicio',
          efecto: 'STOP_MOVED',
          rutas: [],
          desde: '2026-12-14T12:00:00.000Z',
        },
      ],
    });
    expect(otp.llamadas).toHaveLength(1);
    expect(otp.llamadas[0]?.url).toBe('http://otp.test:8080/otp/gtfs/v1');
    expect(otp.llamadas[0]?.query).toContain('station(');
    expect(otp.llamadas[0]?.query).toContain('parentStation');
    expect(otp.llamadas[0]?.query).toContain('activityPeriods');
    expect(otp.llamadas[0]?.variables).toMatchObject({
      id: 'tm:9122',
      desde: AHORA.getTime() / 1000,
    });
  });

  it('asks OTP for the Spanish header and description', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    await app.request(TRONCAL);
    const query = otp.llamadas[0]?.query ?? '';
    expect(query).toContain('alertHeaderText(language: "es")');
    expect(query).toContain('alertDescriptionText(language: "es")');
  });

  it('matches a zonal stop by its _TM code within 60 m, as /salidas does', async () => {
    const { app, otp } = appCon(() => ({
      body: datosRadio([
        {
          distance: 5,
          code: '999Z99_TM',
          patrones: [patronConAlertas('X1', { parada: [alerta('otra')] })],
        },
        {
          distance: 40,
          code: '395A00_TM',
          patrones: [patronConAlertas('B28', { deRuta: [alerta('b28')] })],
        },
      ]),
    }));
    const res = await app.request(ZONAL);
    expect(res.status).toBe(200);
    expect(await titulos(res)).toEqual(['Novedad b28']);
    expect(otp.llamadas[0]?.query).toContain('stopsByRadius(');
    expect(otp.llamadas[0]?.variables).toMatchObject({ radio: 60 });
  });

  it('keeps only the alerts in force now: start inclusive, end exclusive, no period means always', async () => {
    const ahora = AHORA.toISOString();
    const { app } = appCon(
      conAlertas(
        patronConAlertas('A1', {
          parada: [
            alerta('siempre'),
            alerta('empieza-ahora', { activityPeriods: [periodo(ahora, null)] }),
            alerta('termina-ahora', { activityPeriods: [periodo(null, ahora)] }),
            alerta('futura', { activityPeriods: [periodo('2026-12-15T08:00:00-05:00', null)] }),
            alerta('pasada', {
              activityPeriods: [periodo('2026-12-13T08:00:00-05:00', '2026-12-13T09:00:00-05:00')],
            }),
            alerta('segundo-periodo', {
              activityPeriods: [
                periodo('2026-12-13T08:00:00-05:00', '2026-12-13T09:00:00-05:00'),
                periodo('2026-12-14T09:30:00-05:00', '2026-12-14T10:30:00-05:00'),
              ],
            }),
          ],
        }),
      ),
    );
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.novedades).toEqual([
      { titulo: 'Novedad empieza-ahora', efecto: 'DETOUR', rutas: [], desde: ahora },
      {
        titulo: 'Novedad segundo-periodo',
        efecto: 'DETOUR',
        rutas: [],
        desde: '2026-12-14T14:30:00.000Z',
        hasta: '2026-12-14T15:30:00.000Z',
      },
      { titulo: 'Novedad siempre', efecto: 'DETOUR', rutas: [] },
    ]);
  });

  it('puts the newest first and answers at most 10', async () => {
    const alertas = Array.from({ length: 12 }, (_, i) =>
      alerta(`n${i}`, {
        activityPeriods: [
          periodo(new Date(AHORA.getTime() - (i + 1) * 60_000).toISOString(), null),
        ],
      }),
    );
    const { app } = appCon(
      conAlertas(
        patronConAlertas('A1', { parada: alertas.slice(6).reverse() }),
        patronConAlertas('A2', { deRuta: alertas.slice(0, 6) }),
      ),
    );
    expect(await titulos(await app.request(TRONCAL))).toEqual(
      alertas.slice(0, 10).map((a) => a.alertHeaderText),
    );
  });

  it('titles an alert by its description when it has no header, and skips one with no text', async () => {
    const { app } = appCon(
      conAlertas(
        patronConAlertas('A1', {
          parada: [
            alerta('sin-titulo', {
              alertHeaderText: null,
              alertDescriptionText: '  Cierre  del   vagón  ',
              alertEffect: null,
            }),
            alerta('vacia', { alertHeaderText: ' ', alertDescriptionText: '' }),
            alerta('repetida', { alertHeaderText: 'Igual', alertDescriptionText: 'Igual' }),
          ],
        }),
      ),
    );
    expect((await (await app.request(TRONCAL)).json()).novedades).toEqual([
      { titulo: 'Igual', efecto: 'DETOUR', rutas: [] },
      { titulo: 'Cierre del vagón', efecto: 'UNKNOWN_EFFECT', rutas: [] },
    ]);
  });

  it('answers only the news fields, never alert ids or OTP internals', async () => {
    const { app } = appCon(() => ({ body: ESTACION }));
    const texto = await (await app.request(TRONCAL)).text();
    for (const novedad of JSON.parse(texto).novedades)
      for (const campo of Object.keys(novedad))
        expect(['titulo', 'detalle', 'efecto', 'rutas', 'desde', 'hasta']).toContain(campo);
    for (const secreto of ['cierre', 'vagon', 'desvio'])
      expect(texto).not.toContain(`"${secreto}"`);
  });

  it('answers 200 with an empty list when nothing is in force', async () => {
    const { app } = appCon(conAlertas(patronConAlertas('A1')));
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ generado: AHORA.toISOString(), novedades: [] });
  });

  it('shares one answer per stop for 60 seconds and asks OTP again after that', async () => {
    const { app, otp, reloj } = appCon(() => ({ body: ESTACION }));
    await app.request(TRONCAL);
    reloj.ahora = new Date(AHORA.getTime() + 59_000);
    const guardada = await app.request(TRONCAL);
    expect((await guardada.json()).generado).toBe(AHORA.toISOString());
    expect(otp.llamadas).toHaveLength(1);
    reloj.ahora = new Date(AHORA.getTime() + 61_000);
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

  it('answers 503 novedades_unavailable without OTP, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }), { extra: { otp: undefined } });
    for (const ruta of [TRONCAL, ZONAL]) {
      const res = await app.request(ruta);
      expect(res.status).toBe(503);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(await res.json()).toEqual({ error: 'novedades_unavailable' });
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
      expect(await res.json()).toEqual({ error: 'novedades_unavailable' });
      await app.request(TRONCAL);
      expect(otp.llamadas).toHaveLength(2);
    }
  });

  it('answers 404 for a stop the catalogue does not have, asking nobody', async () => {
    const { app, otp } = appCon(() => ({ body: ESTACION }));
    const res = await app.request('/v1/paraderos/zonal-NOEXISTE/novedades');
    expect(res.status).toBe(404);
    expect(res.headers.get('cache-control')).toBeNull();
    expect(await res.json()).toEqual({ error: 'paradero_no_encontrado' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it('keeps /llegadas and /salidas answering as before', async () => {
    const vivo = datosEstacion([
      {
        stoptimesForPatterns: [
          patronVivo('D20', 'Museo del Oro', [
            horaOtp(new Date(AHORA.getTime() + 120_000).toISOString()),
          ]),
        ],
      },
    ]);
    const { app } = appCon(() => ({ body: vivo }));
    const llegadas = await app.request('/v1/paraderos/troncal-09122/llegadas');
    expect(llegadas.status).toBe(200);
    expect(llegadas.headers.get('cache-control')).toBe('public, max-age=20');
    expect((await llegadas.json()).llegadas).toEqual([
      {
        ruta: 'D20',
        hacia: 'Museo del Oro',
        minutos: 2,
        llega: new Date(AHORA.getTime() + 120_000).toISOString(),
      },
    ]);
    const salidas = await app.request('/v1/paraderos/troncal-09122/salidas');
    expect(salidas.status).toBe(200);
    expect((await salidas.json()).fuente).toBe('horario');
  });
});
