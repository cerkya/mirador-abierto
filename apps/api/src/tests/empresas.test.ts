import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { parseConsulta } from '../empresas/consulta.js';
import { normalizarNombre } from '../empresas/nombre.js';
import type { BusquedaEmpresa, Empresa, FichaEmpresa } from '../empresas/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const bancolombia: Empresa = {
  nit: '890903938',
  dv: '8',
  nombre: 'BANCOLOMBIA S.A',
  ciudad: 'MEDELLIN PARA ANTIOQUIA',
  desde: '1945-01-01',
  estado: 'ACTIVA',
  renovado: '2026',
};

const sinMultas = { total: 0, ultima: null };
const resto = { supersolidaria: null, seguro: false, sic: sinMultas };

function appWith(opts: {
  buscar?: (q: BusquedaEmpresa) => Promise<Empresa[]>;
  ficha?: (nit: string) => Promise<FichaEmpresa>;
}) {
  return createApp({
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    now: () => new Date('2026-11-29T12:00:00Z'),
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    empresas: {
      buscar: opts.buscar ?? (async () => []),
      ficha: opts.ficha ?? (async () => ({ rues: null, sfc: null, multas: sinMultas, ...resto })),
    },
  });
}

describe('parseConsulta', () => {
  it.each([
    ['890903938', '890903938'],
    ['890.903.938', '890903938'],
    ['890.903.938-8', '890903938'],
    ['890903938-8', '890903938'],
    ['8909039388', '890903938'],
    [' 890 903 938 ', '890903938'],
    ['900123456', '900123456'],
    ['900.123.456-7', '900123456'],
    ['9001234567', '900123456'],
  ])('reads %s as the NIT %s', (q, nit) => {
    expect(parseConsulta(q)).toEqual({ tipo: 'nit', nit });
  });

  it.each([
    ['Bancolombia', 'BANCOLOMBIA'],
    ['  panadería   la   Esquina ', 'PANADERIA LA ESQUINA'],
    ['Peñaloza 2', 'PENALOZA 2'],
    ['100% café', '100% CAFE'],
  ])('reads %s as the name prefix %s', (q, prefijo) => {
    expect(parseConsulta(q)).toEqual({ tipo: 'nombre', prefijo });
  });

  it.each([
    undefined,
    '',
    '   ',
    'ab',
    'a1',
    '12345',
    '12345678901',
    '123456-7',
    '1234567',
    '123456789',
    '1234567890',
    '12345678-9',
    '790123456',
    '89090393',
    '8909039388-1',
    '1-2',
    '---',
    'x'.repeat(101),
  ])('rejects %j', (q) => {
    expect(parseConsulta(q)).toBeNull();
  });
});

describe('normalizarNombre', () => {
  it.each([
    ['Panadería La Esquina S.A.S.', 'PANADERIA LA ESQUINA'],
    ['PANADERIA  LA ESQUINA SAS', 'PANADERIA LA ESQUINA'],
    ['Peñas y Cía. Ltda.', 'PENAS Y CIA'],
    ['Inversiones X S.A.', 'INVERSIONES X'],
    ['ASAS', 'ASAS'],
  ])('%s -> %s', (entrada, esperado) => {
    expect(normalizarNombre(entrada)).toBe(esperado);
  });
});

describe('GET /v1/empresas', () => {
  it('searches by NIT with dots and a check digit', async () => {
    const calls: BusquedaEmpresa[] = [];
    const app = appWith({
      buscar: async (q) => {
        calls.push(q);
        return [bancolombia];
      },
    });
    const res = await app.request('/v1/empresas?q=890.903.938-8');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ resultados: [bancolombia] });
    expect(calls).toEqual([{ tipo: 'nit', nit: '890903938' }]);
  });

  it('searches by name prefix without accents or case', async () => {
    const calls: BusquedaEmpresa[] = [];
    const app = appWith({
      buscar: async (q) => {
        calls.push(q);
        return [bancolombia];
      },
    });
    const res = await app.request(`/v1/empresas?q=${encodeURIComponent('Bancolómbia')}`);
    expect(res.status).toBe(200);
    expect(calls).toEqual([{ tipo: 'nombre', prefijo: 'BANCOLOMBIA' }]);
  });

  it('answers an empty list when nothing matches', async () => {
    const res = await appWith({}).request('/v1/empresas?q=zzzzz');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ resultados: [] });
  });

  it.each(['', '?q=', '?q=ab', '?q=12', '?q=1-2'])('answers 400 q_invalida for %j', async (qs) => {
    let called = false;
    const app = appWith({
      buscar: async () => {
        called = true;
        return [];
      },
    });
    const res = await app.request(`/v1/empresas${qs}`);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
    expect(called).toBe(false);
  });

  it('answers 503 when the lookup throws', async () => {
    const app = appWith({
      buscar: async () => {
        throw new Error('db down');
      },
    });
    const res = await app.request('/v1/empresas?q=bancolombia');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'empresas_unavailable' });
  });
});

const NOMBRES = [
  'RUES · Cámara de Comercio',
  'Superfinanciera',
  'Supersolidaria',
  'Fogafín / Fogacoop · seguro de depósitos',
  'SIC · sanciones',
  'SECOP · multas',
];
const IDS = ['rues', 'superfinanciera', 'supersolidaria', 'fogafin', 'sic', 'secop_multas'];
const SIN_MULTAS = 'No tiene multas registradas.';
const NO_APARECE = 'No está en este registro.';

describe('GET /v1/empresas/:nit', () => {
  it.each([
    '1234567',
    '1234567890',
    '123456789',
    '790123456',
    '89090393',
  ])('refuses %s without calling the register', async (nit) => {
    const calls: string[] = [];
    const app = appWith({
      ficha: async (n) => {
        calls.push(n);
        return { rues: bancolombia, sfc: null, multas: sinMultas, ...resto };
      },
    });
    const res = await app.request(`/v1/empresas/${nit}`);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
    expect(calls).toEqual([]);
  });

  it('refuses a cédula typed as a search', async () => {
    const calls: BusquedaEmpresa[] = [];
    const app = appWith({
      buscar: async (q) => {
        calls.push(q);
        return [];
      },
    });
    const res = await app.request('/v1/empresas?q=1234567890');
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
    expect(calls).toEqual([]);
  });

  async function ficha(f: FichaEmpresa, path = '/v1/empresas/890903938') {
    const res = await appWith({ ficha: async () => f }).request(path);
    return { res, body: await res.json() };
  }

  it('lists the six sources in order with the Fogafín and Fogacoop name', async () => {
    const { res, body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
    });
    expect(res.status).toBe(200);
    expect(body.fuentes.map((f: { id: string }) => f.id)).toEqual(IDS);
    expect(body.fuentes.map((f: { nombre: string }) => f.nombre)).toEqual(NOMBRES);
    expect(body.fuentes.some((f: { estado: string }) => f.estado === 'pendiente')).toBe(false);
  });

  it('says the entity is watched by Supersolidaria and may take savings', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: true },
    });
    expect(body.fuentes[2]).toEqual({
      id: 'supersolidaria',
      nombre: 'Supersolidaria',
      estado: 'ok',
      detalle: 'La vigila la Supersolidaria. Puede recibir ahorros.',
    });
  });

  it('says only that Supersolidaria watches an entity that takes no savings', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: false },
    });
    expect(body.fuentes[2]).toMatchObject({
      estado: 'ok',
      detalle: 'La vigila la Supersolidaria.',
    });
  });

  it('says the deposits are insured when Fogafín or Fogacoop has the entity', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      seguro: true,
    });
    expect(body.fuentes[3]).toEqual({
      id: 'fogafin',
      nombre: 'Fogafín / Fogacoop · seguro de depósitos',
      estado: 'ok',
      detalle: 'Sus ahorros tienen seguro de depósitos.',
    });
  });

  it('keeps the verdict when deposit insurance and SIC fines find the entity', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      supersolidaria: null,
      seguro: true,
      sic: { total: 3, ultima: '2024-01-01' },
    });
    expect(body.veredicto).toBe('noacc');
  });

  it('answers noacc for an active company renewed this year', async () => {
    const { body } = await ficha({ rues: bancolombia, sfc: null, multas: sinMultas, ...resto });
    expect(body).toEqual({
      empresa: bancolombia,
      veredicto: 'noacc',
      fuentes: [
        {
          id: 'rues',
          nombre: 'RUES · Cámara de Comercio',
          estado: 'ok',
          detalle: 'Activa, renovó en 2026 · MEDELLIN PARA ANTIOQUIA',
        },
        {
          id: 'superfinanciera',
          nombre: 'Superfinanciera',
          estado: 'no_aparece',
          detalle: 'No está en este registro.',
        },
        {
          id: 'supersolidaria',
          nombre: 'Supersolidaria',
          estado: 'no_aparece',
          detalle: NO_APARECE,
        },
        {
          id: 'fogafin',
          nombre: 'Fogafín / Fogacoop · seguro de depósitos',
          estado: 'no_aparece',
          detalle: NO_APARECE,
        },
        {
          id: 'sic',
          nombre: 'SIC · sanciones',
          estado: 'ok',
          detalle: `${SIN_MULTAS} Se busca solo por el nombre.`,
        },
        { id: 'secop_multas', nombre: 'SECOP · multas', estado: 'ok', detalle: SIN_MULTAS },
      ],
    });
  });

  it('accepts the NIT with dots and a check digit', async () => {
    const calls: string[] = [];
    const app = appWith({
      ficha: async (nit) => {
        calls.push(nit);
        return { rues: bancolombia, sfc: null, multas: sinMultas, ...resto };
      },
    });
    const res = await app.request('/v1/empresas/890.903.938-8');
    expect(res.status).toBe(200);
    expect(calls).toEqual(['890903938']);
  });

  it('accepts renewal in the previous year as renewed', async () => {
    const { body } = await ficha({
      rues: { ...bancolombia, renovado: '2025' },
      sfc: null,
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('noacc');
  });

  it('answers norenov when active but renewed before last year', async () => {
    const { body } = await ficha({
      rues: { ...bancolombia, renovado: '2023' },
      sfc: null,
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('norenov');
    expect(body.fuentes[0]).toEqual({
      id: 'rues',
      nombre: 'RUES · Cámara de Comercio',
      estado: 'alerta',
      detalle: 'Activa, última renovación en 2023 · MEDELLIN PARA ANTIOQUIA',
    });
  });

  it('answers norenov when active with no valid renewal year', async () => {
    const { body } = await ficha({
      rues: { ...bancolombia, renovado: null },
      sfc: null,
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('norenov');
    expect(body.fuentes[0].detalle).toBe(
      'Activa, sin renovación registrada · MEDELLIN PARA ANTIOQUIA',
    );
  });

  it('answers cancelada when the only registration is cancelled', async () => {
    const { body } = await ficha({
      rues: { ...bancolombia, estado: 'CANCELADA', renovado: '2019' },
      sfc: null,
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('cancelada');
    expect(body.fuentes[0]).toEqual({
      id: 'rues',
      nombre: 'RUES · Cámara de Comercio',
      estado: 'alerta',
      detalle: 'Cancelada · MEDELLIN PARA ANTIOQUIA',
    });
  });

  it('answers sfc when Superfinanciera has the NIT, even if RUES is cancelled', async () => {
    const { body } = await ficha({
      rues: { ...bancolombia, estado: 'CANCELADA' },
      sfc: { nombre: 'BANCOLOMBIA S.A.', ciudad: 'MEDELLIN' },
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('sfc');
    expect(body.fuentes[1]).toEqual({
      id: 'superfinanciera',
      nombre: 'Superfinanciera',
      estado: 'ok',
      detalle: 'La vigila la Superfinanciera.',
    });
  });

  it('answers sfc with the Superfinanciera name when RUES has nothing', async () => {
    const { body } = await ficha({
      rues: null,
      sfc: { nombre: 'BANCO X', ciudad: 'BOGOTA' },
      multas: sinMultas,
      ...resto,
    });
    expect(body.veredicto).toBe('sfc');
    expect(body.empresa).toEqual({
      nit: '890903938',
      dv: null,
      nombre: 'BANCO X',
      ciudad: 'BOGOTA',
      desde: null,
      estado: null,
      renovado: null,
    });
    expect(body.fuentes[0]).toEqual({
      id: 'rues',
      nombre: 'RUES · Cámara de Comercio',
      estado: 'no_aparece',
      detalle: 'No está en este registro.',
    });
  });

  it('answers none with empresa null when no registry has it', async () => {
    const { res, body } = await ficha({ rues: null, sfc: null, multas: sinMultas, ...resto });
    expect(res.status).toBe(200);
    expect(body.empresa).toBeNull();
    expect(body.veredicto).toBe('none');
    expect(body.fuentes).toHaveLength(6);
  });

  it('answers sol for a cooperative the Supersolidaria lets take savings', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: true },
      seguro: true,
    });
    expect(body.veredicto).toBe('sol');
    expect(body.fuentes[0].estado).toBe('ok');
  });

  it('answers sol even when the Chamber of Commerce record is missing or stale', async () => {
    const sinRues = await ficha({
      rues: null,
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: true },
    });
    expect(sinRues.body.veredicto).toBe('sol');
    const vieja = await ficha({
      rues: { ...bancolombia, renovado: '2019' },
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: true },
    });
    expect(vieja.body.veredicto).toBe('sol');
    expect(vieja.body.fuentes[0].estado).toBe('alerta');
  });

  it('keeps the registry verdict for a supervised entity that cannot take savings', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: false },
    });
    expect(body.veredicto).toBe('noacc');
  });

  it('prefers sfc when both superintendencies list it', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: { nombre: 'BANCOLOMBIA S.A.', ciudad: null },
      multas: sinMultas,
      ...resto,
      supersolidaria: { ahorro: true },
    });
    expect(body.veredicto).toBe('sfc');
  });

  it('raises the SECOP source to alerta on fines without changing the verdict', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: { total: 2, ultima: '2026-03-12' },
      ...resto,
    });
    expect(body.veredicto).toBe('noacc');
    expect(body.fuentes[5]).toEqual({
      id: 'secop_multas',
      nombre: 'SECOP · multas',
      estado: 'alerta',
      detalle: '2 multas registradas, la última en 2026.',
    });
  });

  it('raises the SIC source to alerta with the count and the latest year, saying it is by name', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: sinMultas,
      ...resto,
      sic: { total: 3, ultima: '2024-05-29' },
    });
    expect(body.veredicto).toBe('noacc');
    expect(body.fuentes[4]).toEqual({
      id: 'sic',
      nombre: 'SIC · sanciones',
      estado: 'alerta',
      detalle: '3 multas registradas, la última en 2024. Se busca solo por el nombre.',
    });
  });

  it('uses the singular for one fine and omits an unknown date', async () => {
    const { body } = await ficha({
      rues: bancolombia,
      sfc: null,
      multas: { total: 1, ultima: null },
      ...resto,
    });
    expect(body.fuentes[5].detalle).toBe('1 multa registrada.');
  });

  it.each([
    '/v1/empresas/abc',
    '/v1/empresas/123',
    '/v1/empresas/Bancolombia',
  ])('answers 400 q_invalida for %s', async (path) => {
    const { res, body } = await ficha({ rues: null, sfc: null, multas: sinMultas, ...resto }, path);
    expect(res.status).toBe(400);
    expect(body).toEqual({ error: 'q_invalida' });
  });

  it('answers 503 when the lookup throws', async () => {
    const app = appWith({
      ficha: async () => {
        throw new Error('db down');
      },
    });
    const res = await app.request('/v1/empresas/890903938');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'empresas_unavailable' });
  });
});
