import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { DineroDeps } from '../dinero/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { AHORA, conDinero, filaTasa, filaTrm, sinDinero } from './dinero-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const FUENTE_TRM = {
  nombre: 'Tasa de Cambio Representativa del Mercado (TRM)',
  url: 'https://www.datos.gov.co/d/32sa-8pi3',
};
const FUENTE_TASAS = {
  nombre: 'Tasa de interés bancario corriente y de usura',
  url: 'https://www.datos.gov.co/d/pare-7x5i',
};

function appWith(dinero: DineroDeps | undefined, reloj: { ahora: Date } = { ahora: AHORA }) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    dinero,
    now: () => reloj.ahora,
  });
}

async function pedir(app: ReturnType<typeof appWith>) {
  const res = await app.request('/v1/dinero');
  return { res, json: await res.json() };
}

const diciembre = [filaTasa('CONSUMO Y ORDINARIO', '19.51%'), filaTasa('MICROCREDITO', '38.73%')];

describe('GET /v1/dinero', () => {
  it("answers today's TRM and this month's interest ceilings with their sources", async () => {
    const { res, json } = await pedir(appWith(conDinero([[filaTrm()]], [diciembre])));
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=1800');
    expect(json).toEqual({
      revisado: '2026-12-10T15:00:00.000Z',
      trm: { valor: 3486.37, fecha: '2026-12-10', vigenteHasta: '2026-12-10', fuente: FUENTE_TRM },
      tasas: {
        resolucion: '1908',
        vigenciaDesde: '2026-12-01',
        vigenciaHasta: '2026-12-31',
        fuente: FUENTE_TASAS,
        modalidades: [
          { modalidad: 'CONSUMO Y ORDINARIO', interesBancarioCorriente: 19.51, usura: 29.27 },
          { modalidad: 'MICROCREDITO', interesBancarioCorriente: 38.73, usura: 58.1 },
        ],
      },
    });
  });

  it.each([
    ['19.51%', 19.51, 29.27],
    ['25%', 25, 37.5],
    ['17,3%', 17.3, 25.95],
    ['0.01%', 0.01, 0.02],
    [' 20.33 % ', 20.33, 30.5],
  ])('reads %s as %d and its usura as 1.5 times, rounded to 2 decimals (%d)', async (texto, ibc, usura) => {
    const { json } = await pedir(appWith(conDinero([[filaTrm()]], [[filaTasa('X', texto)]])));
    expect(json.tasas.modalidades).toEqual([
      { modalidad: 'X', interesBancarioCorriente: ibc, usura },
    ]);
  });

  it('keeps only the rows of the newest vigencia', async () => {
    const noviembre = {
      resolucion: '1700',
      vigencia_desde: '2026-11-01T00:00:00.000',
      vigencia_hasta: '2026-11-30T00:00:00.000',
    };
    const filas = [
      filaTasa('CONSUMO Y ORDINARIO', '19.00%', noviembre),
      filaTasa('MICROCREDITO', '38.73%'),
      filaTasa('MICROCREDITO', '37.00%', noviembre),
      filaTasa('CONSUMO Y ORDINARIO', '19.51%'),
    ];
    const { json } = await pedir(appWith(conDinero([[filaTrm()]], [filas])));
    expect(json.tasas.resolucion).toBe('1908');
    expect(json.tasas.vigenciaDesde).toBe('2026-12-01');
    expect(json.tasas.modalidades.map((m: { modalidad: string }) => m.modalidad)).toEqual([
      'CONSUMO Y ORDINARIO',
      'MICROCREDITO',
    ]);
    expect(json.tasas.modalidades[0].interesBancarioCorriente).toBe(19.51);
  });

  it('leaves out a modalidad whose rate cannot be read', async () => {
    const filas = [filaTasa('A', 'n/d'), filaTasa('B', '20%'), filaTasa('', '19%'), null];
    const { json } = await pedir(appWith(conDinero([[filaTrm()]], [filas])));
    expect(json.tasas.modalidades).toEqual([
      { modalidad: 'B', interesBancarioCorriente: 20, usura: 30 },
    ]);
  });

  it('shows the TRM of the newest row', async () => {
    const filas = [
      filaTrm('3500.10', '2026-12-09'),
      filaTrm('3486.37', '2026-12-10'),
      filaTrm('3510.00', '2026-12-06', '2026-12-08'),
    ];
    const { json } = await pedir(appWith(conDinero([filas], [diciembre])));
    expect(json.trm).toEqual({
      valor: 3486.37,
      fecha: '2026-12-10',
      vigenteHasta: '2026-12-10',
      fuente: FUENTE_TRM,
    });
  });

  it('answers the interest rates with trm null when the TRM source fails', async () => {
    const { res, json } = await pedir(appWith(conDinero([new Error('caída')], [diciembre])));
    expect(res.status).toBe(200);
    expect(json.trm).toBeNull();
    expect(json.tasas.modalidades).toHaveLength(2);
  });

  it('answers the TRM with tasas null when the interest rate source fails', async () => {
    const { res, json } = await pedir(appWith(conDinero([[filaTrm()]], [new Error('caída')])));
    expect(res.status).toBe(200);
    expect(json.tasas).toBeNull();
    expect(json.trm.valor).toBe(3486.37);
  });

  it.each([
    ['not a list', { error: 'x' }, { error: 'x' }],
    ['an empty list', [], []],
    ['rows it cannot read', [filaTrm('abc')], [filaTasa('X', '20%', { vigencia_desde: 'ayer' })]],
  ])('treats an answer that is %s as a failure', async (_caso, trm, tasas) => {
    const { res, json } = await pedir(appWith(conDinero([trm], [tasas])));
    expect(res.status).toBe(503);
    expect(json).toEqual({ error: 'fuente_no_disponible' });
  });

  it('answers 503 without a cache header when both sources fail and nothing is cached', async () => {
    for (const deps of [sinDinero, undefined]) {
      const { res, json } = await pedir(appWith(deps));
      expect(res.status).toBe(503);
      expect(res.headers.get('cache-control')).toBeNull();
      expect(json).toEqual({ error: 'fuente_no_disponible' });
    }
  });

  it('asks each source at most once every thirty minutes', async () => {
    const reloj = { ahora: AHORA };
    const dinero = conDinero(
      [[filaTrm('3486.37')], [filaTrm('3490.00', '2026-12-11')]],
      [diciembre],
    );
    const app = appWith(dinero, reloj);
    await Promise.all([pedir(app), pedir(app)]);
    reloj.ahora = new Date(AHORA.getTime() + 29 * 60_000);
    expect((await pedir(app)).json.trm.valor).toBe(3486.37);
    expect(dinero.llamadas).toEqual({ trm: 1, tasas: 1 });
    reloj.ahora = new Date(AHORA.getTime() + 31 * 60_000);
    const { json } = await pedir(app);
    expect(json.trm).toEqual({
      valor: 3490,
      fecha: '2026-12-11',
      vigenteHasta: '2026-12-11',
      fuente: FUENTE_TRM,
    });
    expect(json.revisado).toBe('2026-12-10T15:31:00.000Z');
    expect(dinero.llamadas).toEqual({ trm: 2, tasas: 2 });
  });

  it('gives the last day a weekend TRM applies', async () => {
    const app = appWith(
      conDinero([[filaTrm('3523.12', '2026-12-05', '2026-12-07')]], [diciembre]),
      {
        ahora: AHORA,
      },
    );
    const { json } = await pedir(app);
    expect(json.trm).toEqual({
      valor: 3523.12,
      fecha: '2026-12-05',
      vigenteHasta: '2026-12-07',
      fuente: FUENTE_TRM,
    });
  });

  it('serves the last good answer when both sources fail later', async () => {
    const reloj = { ahora: AHORA };
    const caida = new Error('caída');
    const app = appWith(conDinero([[filaTrm()], caida], [diciembre, caida]), reloj);
    const primera = (await pedir(app)).json;
    reloj.ahora = new Date(AHORA.getTime() + 2 * 60 * 60_000);
    const { res, json } = await pedir(app);
    expect(res.status).toBe(200);
    expect(json).toEqual(primera);
  });

  it('keeps the last good TRM when only the TRM source fails later', async () => {
    const reloj = { ahora: AHORA };
    const caida = new Error('caída');
    const app = appWith(conDinero([[filaTrm()], caida], [diciembre]), reloj);
    await pedir(app);
    reloj.ahora = new Date(AHORA.getTime() + 31 * 60_000);
    const { res, json } = await pedir(app);
    expect(res.status).toBe(200);
    expect(json.trm).toEqual({
      valor: 3486.37,
      fecha: '2026-12-10',
      vigenteHasta: '2026-12-10',
      fuente: FUENTE_TRM,
    });
    expect(json.revisado).toBe('2026-12-10T15:31:00.000Z');
  });

  it('keeps the cached TRM when a later answer brings an older row', async () => {
    const reloj = { ahora: AHORA };
    const dinero = conDinero(
      [[filaTrm('3486.37')], [filaTrm('3500.10', '2026-12-09')]],
      [diciembre],
    );
    const app = appWith(dinero, reloj);
    await pedir(app);
    reloj.ahora = new Date(AHORA.getTime() + 31 * 60_000);
    expect((await pedir(app)).json.trm).toEqual({
      valor: 3486.37,
      fecha: '2026-12-10',
      vigenteHasta: '2026-12-10',
      fuente: FUENTE_TRM,
    });
  });

  it('lists both Superfinanciera datasets in /v1/fuentes under CC BY-SA 4.0', async () => {
    const res = await appWith(sinDinero).request('/v1/fuentes');
    const { fuentes } = await res.json();
    const ids = ['superfinanciera-32sa-8pi3', 'superfinanciera-pare-7x5i'];
    const encontradas = fuentes.filter((f: { id: string }) => ids.includes(f.id));
    expect(encontradas).toEqual([
      {
        id: 'superfinanciera-32sa-8pi3',
        ...FUENTE_TRM,
        entidad: 'Superintendencia Financiera de Colombia',
        licencia: 'CC BY-SA 4.0',
        frecuencia: 'diaria',
        ultimaImportacion: null,
        filas: null,
      },
      {
        id: 'superfinanciera-pare-7x5i',
        ...FUENTE_TASAS,
        entidad: 'Superintendencia Financiera de Colombia',
        licencia: 'CC BY-SA 4.0',
        frecuencia: 'mensual',
        ultimaImportacion: null,
        filas: null,
      },
    ]);
  });
});
