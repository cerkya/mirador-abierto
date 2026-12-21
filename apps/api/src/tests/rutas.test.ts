import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient, type OtpClient } from '../otp/client.js';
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
  bogota,
  bus,
  caminar,
  datosCercanas,
  datosEstacionId,
  datosPlan,
  itinerario,
  lugar,
  type ParadaGtfs,
  plataforma,
  type RespuestasOtp,
  responderOtp,
  zonal,
} from './rutas-fakes.js';
import { AHORA, otpFalso, type RespuestaOtp } from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const CATALOGO = conFilas([
  fila(),
  fila({ codigo: '001A00', nombre: 'C.C. Iserra 100', latitud: 4.69, longitud: -74.06 }),
  fila({ tipo: 'troncal', codigo: '07103', nombre: 'Av. Chile', latitud: 4.66, longitud: -74.06 }),
  fila({
    tipo: 'troncal',
    codigo: '02000',
    nombre: 'Portal Norte',
    latitud: 4.75,
    longitud: -74.04,
  }),
]);

function appCon(respuestas: RespuestasOtp, extra: Partial<AppDeps> = {}) {
  const otp = otpFalso(responderOtp(respuestas));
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
    paraderos: CATALOGO,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
    now: () => reloj.ahora,
    ...extra,
  });
  const planes = () => otp.llamadas.filter((l) => l.query.includes('planConnection'));
  return { app, otp, reloj, planes };
}

const CHILE = plataforma('7103', 'Av. Chile');
const PORTAL = plataforma('2000', 'Portal Norte', 'T2A');
const NUEVA: ParadaGtfs = {
  gtfsId: 'tm:9999A',
  code: null,
  name: 'Estación Nueva A',
  parentStation: { gtfsId: 'tm:9999', name: 'Estación Nueva' },
};
const TRONCAL = '/v1/rutas?desde=troncal-07103&hasta=troncal-02000';

function directo() {
  return itinerario([
    caminar(lugar(null, 'Origen'), lugar(CHILE), bogota('10:02'), 170, 210.4),
    bus('B13', CHILE, PORTAL, bogota('10:05'), bogota('10:30'), {
      color: 'FF0000',
      paradas: 6,
      patron: [
        { name: 'Av. Chile A', parentStation: { name: 'Av. Chile' } },
        { name: 'Portal Norte T2A', parentStation: { name: 'Portal Norte' } },
      ],
    }),
    caminar(lugar(PORTAL), lugar(null, 'Destino'), bogota('10:30'), 240, 300),
  ]);
}

function conTransbordo() {
  return itinerario(
    [
      bus('H75', CHILE, NUEVA, bogota('10:01'), bogota('10:12'), { color: '123456', paradas: 3 }),
      bus('1-8', NUEVA, PORTAL, bogota('10:15'), bogota('10:25'), {
        color: '00ff00',
        headsign: 'Portal  Norte',
        paradas: 1,
      }),
    ],
    1,
  );
}

const RESPUESTA_TRONCAL = {
  fuente: 'horario',
  generado: AHORA.toISOString(),
  opciones: [
    {
      sale: '2026-12-02T15:01:00.000Z',
      llega: '2026-12-02T15:25:00.000Z',
      transbordos: 1,
      caminata: 0,
      tramos: [
        {
          tipo: 'bus',
          ruta: 'H75',
          hacia: 'Estación Nueva',
          sube: { id: 'troncal-07103', nombre: 'Av. Chile', hora: '2026-12-02T15:01:00.000Z' },
          baja: { nombre: 'Estación Nueva', hora: '2026-12-02T15:12:00.000Z' },
          paradas: 3,
        },
        {
          tipo: 'bus',
          ruta: '1-8',
          servicio: 'alimentador',
          hacia: 'Portal Norte',
          sube: { nombre: 'Estación Nueva', hora: '2026-12-02T15:15:00.000Z' },
          baja: { id: 'troncal-02000', nombre: 'Portal Norte', hora: '2026-12-02T15:25:00.000Z' },
          paradas: 1,
        },
      ],
    },
    {
      sale: '2026-12-02T15:02:00.000Z',
      llega: '2026-12-02T15:34:00.000Z',
      transbordos: 0,
      caminata: 7,
      tramos: [
        {
          tipo: 'caminar',
          minutos: 3,
          metros: 210,
          hasta: { id: 'troncal-07103', nombre: 'Av. Chile' },
        },
        {
          tipo: 'bus',
          ruta: 'B13',
          servicio: 'troncal',
          hacia: 'Portal Norte',
          sube: { id: 'troncal-07103', nombre: 'Av. Chile', hora: '2026-12-02T15:05:00.000Z' },
          baja: { id: 'troncal-02000', nombre: 'Portal Norte', hora: '2026-12-02T15:30:00.000Z' },
          paradas: 6,
        },
        {
          tipo: 'caminar',
          minutos: 4,
          metros: 300,
          hasta: { id: 'troncal-02000', nombre: 'Portal Norte' },
        },
      ],
    },
  ],
};

describe('GET /v1/rutas', () => {
  it('plans troncal to troncal by GTFS station ids and answers options sorted by arrival', async () => {
    const { app, otp, planes } = appCon({
      plan: { body: datosPlan([directo(), conTransbordo()]) },
    });
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual(RESPUESTA_TRONCAL);
    expect(
      otp.llamadas.filter((l) => l.query.includes('station(')).map((l) => l.variables.id),
    ).toEqual(expect.arrayContaining(['tm:7103', 'tm:2000']));
    expect(planes()).toHaveLength(1);
    expect(planes()[0]?.url).toBe('http://otp.test:8080/otp/gtfs/v1');
    expect(planes()[0]?.variables).toEqual({
      origen: { location: { stopLocation: { stopLocationId: 'tm:7103' } } },
      destino: { location: { stopLocation: { stopLocationId: 'tm:2000' } } },
      sale: AHORA.toISOString(),
      n: 12,
    });
  });

  it('names hacia from the pattern when the headsign is only the route code', async () => {
    const { app } = appCon({
      plan: {
        body: datosPlan([
          itinerario([
            bus('B13', CHILE, PORTAL, bogota('10:05'), bogota('10:30'), {
              headsign: 'B13',
              patron: [
                { name: 'Av. Chile A', parentStation: { name: 'Av. Chile' } },
                { name: 'Portal Norte T2A', parentStation: { name: 'Portal Norte' } },
              ],
            }),
          ]),
        ]),
      },
    });
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.opciones[0].tramos[0].hacia).toBe('Portal Norte');
  });

  it('leaves hacia out rather than show the bare route code', async () => {
    const { app } = appCon({
      plan: {
        body: datosPlan([
          itinerario([
            bus('B13', CHILE, PORTAL, bogota('10:05'), bogota('10:30'), {
              headsign: 'B13',
              patron: [],
            }),
          ]),
        ]),
      },
    });
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.opciones[0].tramos[0]).not.toHaveProperty('hacia');
  });

  it('keeps at most 12 options', async () => {
    const { app } = appCon({
      plan: { body: datosPlan(Array.from({ length: 15 }, directo)) },
    });
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo.opciones).toHaveLength(12);
    expect(cuerpo).not.toHaveProperty('motivo');
  });

  it('boards a zonal stop by the GTFS stop within 60 m whose code is <cenefa>_TM and maps zonal stops back', async () => {
    const ISERRA = zonal('001A00', 'Cl 100 - Kr 54');
    const { app, otp, planes } = appCon({
      cercanas: (l) =>
        l.variables.lat === 4.588804
          ? {
              body: datosCercanas([
                { distance: 8, gtfsId: 'tm:otra', code: '999A99_TM' },
                { distance: 40, gtfsId: 'tm:z005A13', code: '005A13_TM' },
              ]),
            }
          : { body: datosCercanas([{ distance: 5, gtfsId: 'tm:z001A00', code: '001A00_TM' }]) },
      plan: {
        body: datosPlan([
          itinerario([
            bus('G11', zonal('005A13', 'Ak 14'), ISERRA, bogota('10:10'), bogota('10:50'), {
              color: '0000ff',
              paradas: 20,
            }),
          ]),
        ]),
      },
    });
    const res = await app.request('/v1/rutas?desde=zonal-005A13&hasta=zonal-001A00');
    expect(res.status).toBe(200);
    expect((await res.json()).opciones[0].tramos).toEqual([
      {
        tipo: 'bus',
        ruta: 'G11',
        servicio: 'zonal',
        hacia: 'Cl 100 - Kr 54',
        sube: {
          id: 'zonal-005A13',
          nombre: 'Instituto Nacional de Cancerología',
          hora: '2026-12-02T15:10:00.000Z',
        },
        baja: { id: 'zonal-001A00', nombre: 'C.C. Iserra 100', hora: '2026-12-02T15:50:00.000Z' },
        paradas: 20,
      },
    ]);
    const radio = otp.llamadas.find((l) => l.query.includes('stopsByRadius'));
    expect(radio?.variables).toMatchObject({ lat: 4.588804, lon: -74.084053, radio: 60 });
    expect(planes()[0]?.variables).toMatchObject({
      origen: { location: { stopLocation: { stopLocationId: 'tm:z005A13' } } },
      destino: { location: { stopLocation: { stopLocationId: 'tm:z001A00' } } },
    });
  });

  it('falls back to the catalogue coordinates when no GTFS stop matches the code or the station is unknown', async () => {
    const { app, planes } = appCon({
      estacion: () => ({ body: datosEstacionId(null) }),
      cercanas: () => ({
        body: datosCercanas([{ distance: 3, gtfsId: 'tm:x', code: '999A99_TM' }]),
      }),
      plan: { body: datosPlan([]) },
    });
    const res = await app.request('/v1/rutas?desde=zonal-005A13&hasta=troncal-07103');
    expect(res.status).toBe(200);
    expect(planes()[0]?.variables).toMatchObject({
      origen: { location: { coordinate: { latitude: 4.588804, longitude: -74.084053 } } },
      destino: { location: { coordinate: { latitude: 4.66, longitude: -74.06 } } },
    });
  });

  it('plans from the coordinates of a troncal station that OTP knows with no stops', async () => {
    const { app, planes } = appCon({
      estacion: (id) => ({
        body: { data: { station: id === 'tm:7103' ? { gtfsId: id, stops: [] } : null } },
      }),
      plan: { body: datosPlan([]) },
    });
    await app.request('/v1/rutas?desde=troncal-07103&hasta=zonal-005A13');
    expect(planes()[0]?.variables).toMatchObject({
      origen: { location: { coordinate: { latitude: 4.66, longitude: -74.06 } } },
    });
  });

  it('answers a walk-only itinerary as a normal option, naming the destination stop', async () => {
    const { app } = appCon({
      plan: {
        body: datosPlan(
          [
            itinerario([
              caminar(
                lugar(null, 'Origen'),
                lugar({ gtfsId: 'tm:2000', code: null, name: 'Portal', parentStation: null }),
                bogota('10:00'),
                361,
                480,
              ),
            ]),
          ],
          ['WALKING_BETTER_THAN_TRANSIT'],
        ),
      },
    });
    const cuerpo = await (await app.request(TRONCAL)).json();
    expect(cuerpo).toEqual({
      fuente: 'horario',
      generado: AHORA.toISOString(),
      opciones: [
        {
          sale: '2026-12-02T15:00:00.000Z',
          llega: '2026-12-02T15:06:01.000Z',
          transbordos: 0,
          caminata: 7,
          tramos: [
            {
              tipo: 'caminar',
              minutos: 7,
              metros: 480,
              hasta: { id: 'troncal-02000', nombre: 'Portal Norte' },
            },
          ],
        },
      ],
    });
  });

  it.each([
    [['NO_TRANSIT_CONNECTION'], 'sin_ruta'],
    [[], 'sin_ruta'],
    [['NO_TRANSIT_CONNECTION_IN_SEARCH_WINDOW'], 'sin_servicio'],
    [['WALKING_BETTER_THAN_TRANSIT'], 'a_pie'],
    [['LOCATION_NOT_FOUND'], 'fuera_de_cobertura'],
    [['NO_STOPS_IN_RANGE'], 'fuera_de_cobertura'],
    [['OUTSIDE_BOUNDS'], 'fuera_de_cobertura'],
  ])('answers empty options with motivo when OTP reports %j', async (errores, motivo) => {
    const { app } = appCon({ plan: { body: datosPlan([], errores) } });
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fuente: 'horario',
      generado: AHORA.toISOString(),
      opciones: [],
      motivo,
    });
  });

  it.each([
    '/v1/rutas',
    '/v1/rutas?desde=troncal-07103',
    '/v1/rutas?hasta=troncal-07103',
    '/v1/rutas?desde=&hasta=troncal-07103',
    '/v1/rutas?desde=troncal-07103&hasta=troncal-07103',
  ])('answers 400 paraderos_invalidos for %s without asking OTP', async (ruta) => {
    const { app, otp } = appCon({ plan: { body: datosPlan([]) } });
    const res = await app.request(ruta);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'paraderos_invalidos' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it.each([
    '/v1/rutas?desde=zonal-NOEXISTE&hasta=troncal-07103',
    '/v1/rutas?desde=troncal-07103&hasta=zonal-NOEXISTE',
  ])('answers 404 paradero_no_encontrado for %s without asking OTP', async (ruta) => {
    const { app, otp } = appCon({ plan: { body: datosPlan([]) } });
    const res = await app.request(ruta);
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'paradero_no_encontrado' });
    expect(otp.llamadas).toHaveLength(0);
  });

  it('answers 503 rutas_unavailable when OTP is unset, down, erroring or outside its service period', async () => {
    for (const falla of [
      new Error('connect ECONNREFUSED'),
      { status: 500, body: {} },
      { body: { errors: [{ message: 'boom' }] } },
      { body: datosPlan([], ['OUTSIDE_SERVICE_PERIOD']) },
    ] satisfies RespuestaOtp[]) {
      const { app } = appCon({ plan: falla });
      const res = await app.request(TRONCAL);
      expect(res.status).toBe(503);
      expect(await res.json()).toEqual({ error: 'rutas_unavailable' });
    }
    const sinOtp = appCon({ plan: { body: datosPlan([]) } }, { otp: undefined });
    const res = await sinOtp.app.request(TRONCAL);
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'rutas_unavailable' });
  });

  it('answers 429 limite_excedido past the keyless limit', async () => {
    const { app } = appCon({ plan: { body: datosPlan([]) } }, { anonimosPorMinuto: 1 });
    expect((await app.request(TRONCAL)).status).toBe(200);
    const res = await app.request(TRONCAL);
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
  });

  it('caches an answer per pair for 30 seconds and the id resolutions longer', async () => {
    const { app, otp, reloj, planes } = appCon({ plan: { body: datosPlan([directo()]) } });
    await app.request(TRONCAL);
    reloj.ahora = new Date(AHORA.getTime() + 29_000);
    await app.request(TRONCAL);
    expect(planes()).toHaveLength(1);
    reloj.ahora = new Date(AHORA.getTime() + 31_000);
    await app.request(TRONCAL);
    expect(planes()).toHaveLength(2);
    expect(planes()[1]?.variables.sale).toBe(reloj.ahora.toISOString());
    expect(otp.llamadas.filter((l) => l.query.includes('station('))).toHaveLength(2);
    await app.request('/v1/rutas?desde=troncal-02000&hasta=troncal-07103');
    expect(planes()).toHaveLength(3);
    expect(otp.llamadas.filter((l) => l.query.includes('station('))).toHaveLength(2);
  });

  it('gives the plan 8 seconds and the stop lookups the client default', async () => {
    const opciones: [string, unknown][] = [];
    const otp: OtpClient = {
      async consultar<T>(query: string, variables: Record<string, unknown>, extra?: unknown) {
        opciones.push([query.includes('planConnection') ? 'plan' : 'parada', extra]);
        return (
          query.includes('planConnection')
            ? datosPlan([]).data
            : datosEstacionId(String(variables.id)).data
        ) as T;
      },
    };
    const { app } = appCon({ plan: { body: datosPlan([]) } }, { otp });
    expect((await app.request(TRONCAL)).status).toBe(200);
    expect(opciones).toEqual([
      ['parada', undefined],
      ['parada', undefined],
      ['plan', { timeoutMs: 8000 }],
    ]);
  });

  it('does not cache a failed plan', async () => {
    let falla = true;
    const { app } = appCon({
      plan: () => (falla ? new Error('down') : { body: datosPlan([]) }),
    });
    expect((await app.request(TRONCAL)).status).toBe(503);
    falla = false;
    expect((await app.request(TRONCAL)).status).toBe(200);
  });
});

describe('OTP client', () => {
  it('lets one query wait longer than the client default', async () => {
    const lento: typeof fetch = (_url, init) =>
      new Promise((resolve, reject) => {
        const t = setTimeout(
          () => resolve(new Response(JSON.stringify({ data: { ok: true } }))),
          40,
        );
        init?.signal?.addEventListener('abort', () => {
          clearTimeout(t);
          reject(new Error('aborted'));
        });
      });
    const cliente = createOtpClient({ baseUrl: 'http://otp.test', fetch: lento, timeoutMs: 5 });
    await expect(cliente.consultar('{ ok }', {})).rejects.toThrow();
    await expect(cliente.consultar('{ ok }', {}, { timeoutMs: 1000 })).resolves.toEqual({
      ok: true,
    });
  });
});
