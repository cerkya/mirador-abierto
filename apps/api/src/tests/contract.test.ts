import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { conRmcab, estacionRmcab, sinAire } from './aire-fakes.js';
import { patronConBuses, vehiculo } from './buses-fakes.js';
import { conCiclorrutas, filaCiclorruta } from './ciclorrutas-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { conDinero, filaTasa, filaTrm, sinDinero } from './dinero-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { horaOtp, patronVivo } from './llegadas-fakes.js';
import { conLugares, filaLugar } from './lugares-fakes.js';
import { conFilas as conMedicamentos, fila as registro } from './medicamentos-fakes.js';
import { alerta, patronConAlertas, periodo } from './novedades-fakes.js';
import { conObras, filaObra } from './obras-fakes.js';
import { conFilas as conParaderos, fila as paradero } from './paraderos-fakes.js';
import { CIUDAD_DE_PRUEBA } from './pico-y-placa-fakes.js';
import { conPlata, datosPlata, mayorCrudo } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import {
  bogota,
  bus,
  caminar,
  datosPlan,
  itinerario,
  lugar,
  plataforma,
  responderOtp,
} from './rutas-fakes.js';
import { datosEstacion, otpFalso, type RespuestaOtp } from './salidas-fakes.js';
import { conWifi, filaWifi, sinWifi } from './wifi-fakes.js';

const DIR = new URL('../../contract/', import.meta.url);
const SUMS = 'SHA256SUMS';
const UPDATE = process.env.UPDATE_CONTRACT === '1';
const REGENERATE =
  'UPDATE_CONTRACT=1 pnpm --filter @mirador/api exec vitest run src/tests/contract.test.ts';

const base: AppDeps = {
  version: '1.0.0',
  checkDb: async () => true,
  latestRuns: async () =>
    new Map([['rues-c82u-588k', { finishedAt: new Date('2026-11-29T05:00:00Z'), rows: 1234 }]]),
  aire: sinAire,
  clinicas: sinClinicas,
  empresas: sinEmpresas,
  medicamentos: conMedicamentos([]),
  obras: conObras([]),
  paraderos: conParaderos([]),
  plata: conPlata(null),
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
  now: () => new Date('2026-11-30T12:00:00Z'),
};

const empresa = {
  nit: '890903938',
  dv: '8',
  nombre: 'BANCOLOMBIA S.A.',
  ciudad: 'MEDELLIN',
  desde: '1945-01-24',
  estado: 'ACTIVA',
  renovado: '2026',
};

const PARADEROS_RUTAS = conParaderos([
  paradero({ tipo: 'troncal', codigo: '07103', nombre: 'Av. Chile', direccion: null }),
  paradero({ tipo: 'troncal', codigo: '02000', nombre: 'Portal Norte', direccion: null }),
]);

function rutasCon(plan: RespuestaOtp): Partial<AppDeps> {
  const otp = otpFalso(responderOtp({ plan }));
  return {
    paraderos: PARADEROS_RUTAS,
    otp: createOtpClient({ baseUrl: 'http://otp.test', fetch: otp.fetch }),
  };
}

const DIA = '2026-11-30';
const CHILE = plataforma('7103', 'Av. Chile');
const PORTAL = plataforma('2000', 'Portal Norte', 'T2A');
const NUEVA = {
  gtfsId: 'tm:9999A',
  code: null,
  name: 'Estación Nueva A',
  parentStation: { gtfsId: 'tm:9999', name: 'Estación Nueva' },
};
const RUTAS = '/v1/rutas?desde=troncal-07103&hasta=troncal-02000';

const LLEGADAS: Partial<AppDeps> = {
  paraderos: conParaderos([
    paradero({ tipo: 'troncal', codigo: '09122', nombre: 'Calle 72', direccion: null }),
  ]),
  otp: createOtpClient({
    baseUrl: 'http://otp.test:8080',
    fetch: otpFalso(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronVivo('C15', 'Portal Suba', [horaOtp('2026-11-30T12:09:00Z')]),
            patronVivo('D20', 'Museo del Oro', [horaOtp('2026-11-30T12:02:00Z')]),
          ],
        },
      ]),
    })).fetch,
  }),
};

const AL_MINUTO = { lastUpdate: '2026-11-30T06:59:40-05:00' };

const BUSES: Partial<AppDeps> = {
  paraderos: LLEGADAS.paraderos,
  otp: createOtpClient({
    baseUrl: 'http://otp.test:8080',
    fetch: otpFalso(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronConBuses('D20', ['tm:7103C', 'tm:9118C', 'tm:9119C', 'tm:9122C'], 3, [
              vehiculo(4.6489, -74.0636, { parada: 'tm:9119C', ...AL_MINUTO }),
              vehiculo(4.6422, -74.0668, { parada: 'tm:7103C', ...AL_MINUTO }),
              vehiculo(4.6401, -74.0679, AL_MINUTO),
            ]),
          ],
        },
      ]),
    })).fetch,
  }),
};

const NOVEDADES: Partial<AppDeps> = {
  paraderos: LLEGADAS.paraderos,
  otp: createOtpClient({
    baseUrl: 'http://otp.test:8080',
    fetch: otpFalso(() => ({
      body: datosEstacion([
        {
          stoptimesForPatterns: [
            patronConAlertas('D20', {
              estacion: [
                alerta('cierre', {
                  alertHeaderText: 'Estación Calle 72 cerrada',
                  alertDescriptionText: 'Por obras, usa la estación Calle 76.',
                  alertEffect: 'NO_SERVICE',
                  activityPeriods: [
                    periodo('2026-11-30T05:00:00-05:00', '2026-11-30T18:00:00-05:00'),
                  ],
                }),
              ],
              deRuta: [
                alerta('desvio', {
                  alertHeaderText: 'Desvío de la ruta D20',
                  alertEffect: 'DETOUR',
                  activityPeriods: [periodo('2026-11-30T06:00:00-05:00', null)],
                }),
              ],
            }),
          ],
        },
      ]),
    })).fetch,
  }),
};

const cases: { file: string; path: string; deps?: Partial<AppDeps>; status?: number }[] = [
  { file: 'healthz', path: '/healthz' },
  {
    file: 'aire',
    path: '/v1/aire',
    deps: {
      aire: conRmcab([
        estacionRmcab(9, '38,3', {}, '2026-11-30 06:00'),
        estacionRmcab(12, '8,1', { name: 'Kennedy' }, '2026-11-30 06:00'),
      ]),
    },
  },
  { file: 'v1', path: '/v1' },
  {
    file: 'rutas',
    path: RUTAS,
    deps: rutasCon({
      body: datosPlan([
        itinerario([
          caminar(lugar(null, 'Origen'), lugar(CHILE), bogota('07:02', DIA), 170, 210),
          bus('B13', CHILE, PORTAL, bogota('07:05', DIA), bogota('07:30', DIA), {
            color: 'ff0000',
            paradas: 6,
          }),
        ]),
        itinerario(
          [
            bus('H75', CHILE, NUEVA, bogota('07:01', DIA), bogota('07:12', DIA), {
              color: '123456',
              paradas: 3,
            }),
            bus('1-8', NUEVA, PORTAL, bogota('07:15', DIA), bogota('07:25', DIA), {
              color: '00ff00',
              headsign: 'Portal Norte',
              paradas: 1,
            }),
            caminar(lugar(PORTAL), lugar(null, 'Destino'), bogota('07:25', DIA), 240, 300),
          ],
          1,
        ),
      ]),
    }),
  },
  {
    file: 'rutas.sin-ruta',
    path: RUTAS,
    deps: rutasCon({ body: datosPlan([], ['NO_TRANSIT_CONNECTION']) }),
  },
  {
    file: 'rutas.paradero-no-encontrado',
    path: '/v1/rutas?desde=zonal-NOEXISTE&hasta=troncal-02000',
    deps: rutasCon({ body: datosPlan([]) }),
    status: 404,
  },
  {
    file: 'dinero',
    path: '/v1/dinero',
    deps: {
      dinero: conDinero(
        [[filaTrm('3486.37', '2026-12-10')]],
        [
          [
            filaTasa('CONSUMO Y ORDINARIO', '19.51%'),
            filaTasa('MICROCREDITO', '38.73%'),
            filaTasa('CONSUMO Y ORDINARIO', '19.00%', {
              vigencia_desde: '2026-11-01T00:00:00.000',
            }),
          ],
        ],
      ),
    },
  },
  { file: 'dinero.sin-fuente', path: '/v1/dinero', deps: { dinero: sinDinero }, status: 503 },
  { file: 'fuentes', path: '/v1/fuentes' },
  {
    file: 'empresas',
    path: '/v1/empresas?q=bancolombia',
    deps: {
      empresas: {
        ...sinEmpresas,
        buscar: async () => [
          empresa,
          {
            ...empresa,
            nit: '900123456',
            dv: null,
            ciudad: null,
            desde: null,
            estado: null,
            renovado: null,
          },
        ],
      },
    },
  },
  { file: 'empresas.vacia', path: '/v1/empresas?q=nadie%20se%20llama%20asi' },
  {
    file: 'empresas-nit',
    path: '/v1/empresas/890903938',
    deps: {
      empresas: {
        ...sinEmpresas,
        ficha: async () => ({
          rues: empresa,
          sfc: { nombre: 'BANCOLOMBIA S.A.', ciudad: null },
          supersolidaria: null,
          seguro: true,
          multas: { total: 2, ultima: '2025-06-01' },
          sic: { total: 0, ultima: null },
        }),
      },
    },
  },
  { file: 'empresas-nit.sin-registro', path: '/v1/empresas/900000001' },
  {
    file: 'medicamentos-catalogo',
    path: '/v1/medicamentos/catalogo',
    deps: {
      medicamentos: conMedicamentos([
        registro({ vencimientos: ['2030-05-01'] }),
        registro({
          registro: 'INVIMA M-000001',
          producto: null,
          titular: null,
          estadoregistro: 'Vencido',
          principios: [],
          forma: null,
          via: null,
          presentaciones: [],
        }),
      ]),
    },
  },
  { file: 'medicamentos-catalogo.vacio', path: '/v1/medicamentos/catalogo' },
  {
    file: 'obras',
    path: '/v1/obras?ciudad=Ibagu%C3%A9',
    deps: {
      obras: conObras([
        filaObra(),
        filaObra({
          id_contrato: 'CO1.PCCNTR.2',
          objeto_del_contrato: null,
          nombre_entidad: null,
          valor_del_contrato: null,
          valor_pagado: null,
          fecha_de_fin_del_contrato: null,
          proveedor_adjudicado: null,
          urlproceso: null,
          source_updated_at: null,
        }),
      ]),
    },
  },
  { file: 'obras.vacia', path: '/v1/obras?ciudad=Ibagu%C3%A9' },
  {
    file: 'paraderos',
    path: '/v1/paraderos',
    deps: {
      paraderos: conParaderos([
        paradero(),
        paradero({ codigo: 'TM0001', tipo: 'troncal', nombre: 'Portal Norte', direccion: null }),
      ]),
    },
  },
  { file: 'paraderos-buses', path: '/v1/paraderos/troncal-09122/buses?ruta=D20', deps: BUSES },
  { file: 'paraderos-llegadas', path: '/v1/paraderos/troncal-09122/llegadas', deps: LLEGADAS },
  { file: 'paraderos-novedades', path: '/v1/paraderos/troncal-09122/novedades', deps: NOVEDADES },
  {
    file: 'plata',
    path: '/v1/plata?ciudad=Ibagu%C3%A9',
    deps: {
      plata: conPlata(
        datosPlata({
          departamento: null,
          porTipo: [
            { nombre: 'Prestación de servicios', total: '10.5', contratos: 3 },
            { nombre: null, total: null, contratos: 1 },
          ],
          porEntidad: [
            { nombre: 'ALCALDIA DE IBAGUE', total: '10', contratos: 3 },
            { nombre: null, total: '4', contratos: 1 },
          ],
          mayores: [
            mayorCrudo(),
            mayorCrudo({
              id_contrato: 'CO1.PCCNTR.2',
              nombre_entidad: null,
              proveedor_adjudicado: null,
              fecha_de_firma: null,
              urlproceso: null,
            }),
          ],
          otras: [],
        }),
      ),
    },
  },
  { file: 'plata.sin-datos', path: '/v1/plata?ciudad=Nowhere' },
  {
    file: 'precios',
    path: '/v1/precios',
    deps: {
      precios: {
        ...sinPrecios,
        boletin: async () => ({
          fecha: '2026-11-27',
          fuente: 'corabastos-boletin',
          items: [
            {
              producto: 'Papa pastusa',
              presentacion: 'Bulto 50 kg',
              cantidad: 50,
              precioExtra: 120000,
              precioPrimera: 110000,
              libraExtra: 1200,
              libraPrimera: 1100,
              variacion: 'sube',
            },
            {
              producto: 'Huevo AA',
              presentacion: 'Cubeta 30 unidades',
              cantidad: 30,
              precioExtra: null,
              precioPrimera: 15000,
              libraExtra: null,
              libraPrimera: null,
              variacion: null,
            },
          ],
        }),
      },
    },
  },
  { file: 'precios.sin-boletin', path: '/v1/precios' },
  {
    file: 'precios-sipsa-mercados',
    path: '/v1/precios/sipsa/mercados',
    deps: {
      precios: {
        ...sinPrecios,
        mercadosSipsa: async () => [
          {
            municipioId: '05001',
            municipio: 'MEDELLÍN',
            departamento: 'ANTIOQUIA',
            fuenteId: 56,
            fuente: 'Medellín, Central Mayorista de Antioquia',
            fecha: '2026-12-07',
          },
        ],
      },
    },
  },
  { file: 'precios-sipsa-mercados.vacio', path: '/v1/precios/sipsa/mercados' },
  {
    file: 'precios-sipsa',
    path: '/v1/precios/sipsa?municipio=05001',
    deps: {
      precios: {
        ...sinPrecios,
        sipsa: async () => ({
          municipioId: '05001',
          municipio: 'MEDELLÍN',
          departamento: 'ANTIOQUIA',
          mercados: [
            {
              fuenteId: 56,
              fuente: 'Medellín, Central Mayorista de Antioquia',
              fecha: '2026-12-07',
              items: [
                {
                  articulo: 'Cebolla junca',
                  grupo: 'VERDURAS Y HORTALIZAS',
                  minimoKg: 1200,
                  maximoKg: 1500,
                  promedioKg: 1350,
                },
              ],
            },
          ],
        }),
      },
    },
  },
  { file: 'pico-y-placa', path: '/v1/pico-y-placa' },
  { file: 'pico-y-placa.bogota', path: '/v1/pico-y-placa?municipio=11001' },
  {
    file: 'pico-y-placa.municipio',
    path: '/v1/pico-y-placa?municipio=00002',
    deps: { picoYPlaca: [CIUDAD_DE_PRUEBA] },
  },
  { file: 'pico-y-placa.sin-datos', path: '/v1/pico-y-placa?municipio=05001', status: 404 },
  {
    file: 'pico-y-placa.municipio-invalido',
    path: '/v1/pico-y-placa?municipio=bogota',
    status: 400,
  },
  { file: 'pico-y-placa-ciudades', path: '/v1/pico-y-placa/ciudades' },
  {
    file: 'lugares',
    path: '/v1/lugares',
    deps: {
      lugares: conLugares([
        filaLugar({
          codigo: 'osm-r10307846',
          nombre: 'Universidad Nacional de Colombia',
          tipo: 'universidad',
          latitud: 4.637826,
          longitud: -74.084724,
          radio: 600,
          alias: ['la nacho', 'unal'],
        }),
        filaLugar({ alias: ['UPZ Chapinero'] }),
        filaLugar({
          codigo: 'mirador-zona-t',
          nombre: 'Zona T',
          tipo: 'interes',
          latitud: 4.6677,
          longitud: -74.054,
        }),
      ]),
    },
  },
  {
    file: 'ciclorrutas',
    path: '/v1/ciclorrutas',
    deps: {
      ciclorrutas: conCiclorrutas([
        filaCiclorruta('34000461', [
          [-74.06, 4.61],
          [-74.05921, 4.61087],
          [-74.059, 4.612],
        ]),
        filaCiclorruta('34006243-1', [
          [-74.08, 4.61],
          [-74.04, 4.61],
        ]),
        filaCiclorruta('34008874', [
          [-74.09747, 4.68411],
          [-74.09745, 4.68414],
        ]),
      ]),
    },
  },
  {
    file: 'wifi',
    path: '/v1/wifi',
    deps: {
      wifi: conWifi([
        filaWifi(),
        filaWifi({ codigo: '42', nombre: 'Biblioteca El Tunal', direccion: null }),
        filaWifi({
          codigo: 'pereira:row-1',
          nombre: 'ALTAGRACIA',
          direccion: 'PARQUE PRINCIPAL ALTAGRACIA',
          latitud: 4.740152,
          longitud: -75.712668,
          fuente: 'pereira-zonas-wifi',
        }),
      ]),
    },
  },
];

async function served(path: string, deps: Partial<AppDeps> = {}, status = 200) {
  const res = await createApp({ ...base, ...deps }).request(path);
  expect(res.status).toBe(status);
  const raw = Buffer.from(await res.arrayBuffer());
  const text =
    res.headers.get('Content-Encoding') === 'gzip'
      ? gunzipSync(raw).toString('utf8')
      : raw.toString('utf8');
  return `${JSON.stringify(JSON.parse(text), null, 2)}\n`;
}

const sha256 = (text: string) => createHash('sha256').update(text).digest('hex');
const read = (name: string) => readFileSync(new URL(name, DIR), 'utf8');

describe('API contract fixtures (apps/api/contract)', async () => {
  const bodies = new Map<string, string>();
  for (const c of cases) bodies.set(`${c.file}.json`, await served(c.path, c.deps, c.status));
  const sums = `${[...bodies]
    .sort(([a], [b]) => (a < b ? -1 : 1))
    .map(([name, body]) => `${sha256(body)}  ${name}`)
    .join('\n')}\n`;

  if (UPDATE) {
    mkdirSync(DIR, { recursive: true });
    for (const f of readdirSync(DIR)) if (f !== SUMS && !bodies.has(f)) rmSync(new URL(f, DIR));
    for (const [name, body] of bodies) writeFileSync(new URL(name, DIR), body);
    writeFileSync(new URL(SUMS, DIR), sums);
  }

  it.each([...bodies.keys()])('%s matches what the handler serves', (name) => {
    expect(existsSync(new URL(name, DIR)), `missing; run ${REGENERATE}`).toBe(true);
    expect(read(name), `changed; run ${REGENERATE} and commit`).toBe(bodies.get(name));
  });

  it('holds no fixture the handlers no longer serve', () => {
    const extra = readdirSync(DIR).filter((f) => f !== SUMS && !bodies.has(f));
    expect(extra, `orphans; run ${REGENERATE}`).toEqual([]);
  });

  it('SHA256SUMS matches every fixture', () => {
    expect(read(SUMS), `run ${REGENERATE}`).toBe(sums);
  });
});
