import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { createIndiceParaderos } from '../paraderos/indice.js';
import { createRutas, MAXIMO_PLANES, REINTENTO_RUTAS_S, RutasOcupadas } from '../viajes/rutas.js';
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
import { datosPlan, responderOtp } from './rutas-fakes.js';
import { AHORA, datosEstacion, type LlamadaOtp, otpFalso } from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const ESTACIONES = ['07103', '02000', '09122', '03001', '04002', '05003', '06004', '08005'];

const CATALOGO = conFilas(
  ESTACIONES.map((codigo, i) =>
    fila({
      tipo: 'troncal',
      codigo,
      nombre: `Estación ${codigo}`,
      latitud: 4.6 + i / 100,
      longitud: -74.06,
    }),
  ),
);

function par(i: number): string {
  return `/v1/rutas?desde=troncal-${ESTACIONES[0]}&hasta=troncal-${ESTACIONES[i + 1]}`;
}

const LLEGADAS = datosEstacion([
  {
    stoptimesForPatterns: [
      patronVivo('D20', 'Museo del Oro', [
        horaOtp(new Date(AHORA.getTime() + 120_000).toISOString()),
      ]),
    ],
  },
]);

const responder = responderOtp({ plan: { body: datosPlan([]) } });

function otpConPlanesRetenidos() {
  const pendientes: (() => void)[] = [];
  let colgado = false;
  const base = otpFalso((llamada: LlamadaOtp) =>
    llamada.query.includes('stoptimesForPatterns') ? { body: LLEGADAS } : responder(llamada),
  );
  const fetchFalso: typeof fetch = async (input, init) => {
    const cuerpo = String(init?.body);
    if (colgado)
      return new Promise<Response>((_, falla) =>
        init?.signal?.addEventListener('abort', () => falla(new Error('aborted'))),
      );
    if (cuerpo.includes('planConnection'))
      await new Promise<void>((soltar) => pendientes.push(soltar));
    return base.fetch(input, init);
  };
  return {
    fetch: fetchFalso,
    llamadas: base.llamadas,
    planes: () => base.llamadas.filter((l) => l.query.includes('planConnection')),
    retenidos: () => pendientes.length,
    soltar() {
      for (const s of pendientes.splice(0)) s();
    },
    colgar(valor: boolean) {
      colgado = valor;
    },
  };
}

function appCon(timeoutMs?: number) {
  const otp = otpConPlanesRetenidos();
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
    otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch, timeoutMs }),
    now: () => reloj.ahora,
  });
  return { app, otp, reloj };
}

async function esperar(condicion: () => boolean) {
  for (let i = 0; i < 100 && !condicion(); i++) await new Promise((r) => setTimeout(r, 1));
  expect(condicion()).toBe(true);
}

describe('GET /v1/rutas shared plans', () => {
  it('sends one OTP plan for simultaneous identical requests and answers each the same', async () => {
    const { app, otp } = appCon();
    const pedidos = [1, 2, 3].map(() => app.request(par(0)));
    await esperar(() => otp.retenidos() === 1);
    otp.soltar();
    const respuestas = await Promise.all(pedidos);
    const cuerpos = await Promise.all(respuestas.map((r) => r.json()));
    for (const r of respuestas) expect(r.status).toBe(200);
    expect(cuerpos[1]).toEqual(cuerpos[0]);
    expect(cuerpos[2]).toEqual(cuerpos[0]);
    expect(otp.planes()).toHaveLength(1);
  });

  it('plans again for the same pair in the next time bucket', async () => {
    const { app, otp, reloj } = appCon();
    const primero = app.request(par(0));
    await esperar(() => otp.retenidos() === 1);
    reloj.ahora = new Date(AHORA.getTime() + 30_000);
    const segundo = app.request(par(0));
    await esperar(() => otp.retenidos() === 2);
    otp.soltar();
    expect((await primero).status).toBe(200);
    expect((await segundo).status).toBe(200);
    expect(otp.planes()).toHaveLength(2);
  });
});

describe('GET /v1/rutas concurrency cap', () => {
  it(`plans at most ${MAXIMO_PLANES} trips at once and answers 503 with Retry-After beyond them`, async () => {
    const { app, otp } = appCon();
    const lentas = Array.from({ length: MAXIMO_PLANES }, (_, i) => app.request(par(i)));
    await esperar(() => otp.retenidos() === MAXIMO_PLANES);
    const antes = otp.llamadas.length;
    const res = await app.request(par(MAXIMO_PLANES));
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'rutas_unavailable' });
    expect(res.headers.get('retry-after')).toBe(String(REINTENTO_RUTAS_S));
    expect(otp.llamadas).toHaveLength(antes);
    otp.soltar();
    for (const lenta of await Promise.all(lentas)) expect(lenta.status).toBe(200);
    const despues = app.request(par(MAXIMO_PLANES));
    await esperar(() => otp.retenidos() === 1);
    otp.soltar();
    expect((await despues).status).toBe(200);
  });

  it('still answers a stop the catalogue does not have with 404 while busy', async () => {
    const { app, otp } = appCon();
    const lentas = Array.from({ length: MAXIMO_PLANES }, (_, i) => app.request(par(i)));
    await esperar(() => otp.retenidos() === MAXIMO_PLANES);
    const res = await app.request('/v1/rutas?desde=troncal-07103&hasta=troncal-99999');
    expect(res.status).toBe(404);
    otp.soltar();
    await Promise.all(lentas);
  });

  it('keeps live arrivals out of the planning cap', async () => {
    const { app, otp } = appCon();
    const lentas = Array.from({ length: MAXIMO_PLANES }, (_, i) => app.request(par(i)));
    await esperar(() => otp.retenidos() === MAXIMO_PLANES);
    const res = await app.request('/v1/paraderos/troncal-09122/llegadas');
    expect(res.status).toBe(200);
    expect((await res.json()).llegadas).toHaveLength(1);
    otp.soltar();
    await Promise.all(lentas);
  });

  it('answers 503 rutas_unavailable when OTP times out, and frees the slots', async () => {
    const { app, otp } = appCon(5);
    otp.colgar(true);
    const caidas = await Promise.all(
      Array.from({ length: MAXIMO_PLANES + 1 }, (_, i) => app.request(par(i))),
    );
    for (const r of caidas) {
      expect(r.status).toBe(503);
      expect(await r.json()).toEqual({ error: 'rutas_unavailable' });
    }
    otp.colgar(false);
    const siguiente = app.request(par(MAXIMO_PLANES + 1));
    await esperar(() => otp.retenidos() === 1);
    otp.soltar();
    expect((await siguiente).status).toBe(200);
  });

  it('rejects past the cap with RutasOcupadas, which carries the seconds to wait', async () => {
    const otp = otpConPlanesRetenidos();
    const rutas = createRutas(
      {
        indice: createIndiceParaderos(CATALOGO),
        otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
      },
      () => AHORA,
    );
    const lentas = Array.from({ length: MAXIMO_PLANES }, (_, i) =>
      rutas(`troncal-${ESTACIONES[0]}`, `troncal-${ESTACIONES[i + 1]}`),
    );
    await esperar(() => otp.retenidos() === MAXIMO_PLANES);
    const rechazo = await rutas(`troncal-${ESTACIONES[0]}`, `troncal-${ESTACIONES[7]}`).catch(
      (e: unknown) => e,
    );
    expect(rechazo).toBeInstanceOf(RutasOcupadas);
    expect((rechazo as RutasOcupadas).segundos).toBe(REINTENTO_RUTAS_S);
    otp.soltar();
    await Promise.all(lentas);
  });
});
