import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import {
  CONJUNTOS_PICO_Y_PLACA,
  type ConjuntoPicoYPlaca,
  type EsquemaDiaFijo,
  type ReglaMunicipal,
} from '../pico-y-placa/ciudades.js';
import { PICO_Y_PLACA } from '../pico-y-placa/reglas.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { CIUDAD_DE_PRUEBA } from './pico-y-placa-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const deps: AppDeps = {
  version: 't',
  checkDb: async () => false,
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
};
const app = createApp(deps);

type Regla = {
  vehiculo: string;
  vigenteDesde: string;
  fuente: { nombre: string; url: string };
  esquema: Record<string, unknown>;
  horario?: { dias: number[]; desde: string; hasta: string };
};

async function reglas(): Promise<{ ciudad: string; revisado: string; reglas: Regla[] }> {
  const res = await app.request('/v1/pico-y-placa');
  expect(res.status).toBe(200);
  return res.json();
}

const DIGITOS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];

describe('GET /v1/pico-y-placa', () => {
  it('answers Bogotá rules for cars, taxis and motorcycles without the database', async () => {
    const res = await app.request('/v1/pico-y-placa');
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=86400');
    const body = await reglas();
    expect(body.ciudad).toBe('Bogotá');
    expect(body.revisado).toBe('2026-11-30');
    expect(body.reglas.map((r) => r.vehiculo)).toEqual(['particular', 'taxi', 'moto']);
  });

  it('gives each rule a valid-from date and its decree with a link', async () => {
    for (const r of (await reglas()).reglas) {
      expect(r.vigenteDesde).toBe('2025-12-22');
      expect(r.fuente.nombre).toMatch(/^Decreto Distrital 652 de 2025, /);
      expect(r.fuente.url).toBe(
        'https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872',
      );
    }
  });

  it('restricts cars Monday to Friday 6:00-21:00, 1-5 on even days and 6-0 on odd days', async () => {
    const carro = (await reglas()).reglas[0];
    expect(carro.horario).toEqual({ dias: [1, 2, 3, 4, 5], desde: '06:00', hasta: '21:00' });
    expect(carro.esquema).toEqual({
      tipo: 'par-impar',
      festivos: 'sin-medida',
      restringidosDiaPar: [1, 2, 3, 4, 5],
      restringidosDiaImpar: [6, 7, 8, 9, 0],
    });
  });

  it('rotates taxi pairs every Monday to Saturday from the 1 October 2026 calendar', async () => {
    const taxi = (await reglas()).reglas[1];
    expect(taxi.horario).toEqual({ dias: [1, 2, 3, 4, 5, 6], desde: '05:30', hasta: '21:00' });
    expect(taxi.esquema).toEqual({
      tipo: 'rotacion',
      festivos: 'sin-medida',
      pares: [
        [1, 2],
        [3, 4],
        [5, 6],
        [7, 8],
        [9, 0],
      ],
      diasQueAvanzan: [1, 2, 3, 4, 5, 6],
      ancla: { fecha: '2026-10-01', par: [5, 6] },
    });
    const pares = (taxi.esquema.pares as number[][]).flat().sort();
    expect(pares).toEqual(DIGITOS);
  });

  it('exempts motorcycles', async () => {
    const moto = (await reglas()).reglas[2];
    expect(moto.esquema).toEqual({ tipo: 'exento' });
    expect(moto.fuente.nombre).toContain('230');
  });

  it('splits the ten digits between even and odd days for cars', async () => {
    const e = (await reglas()).reglas[0].esquema;
    const todos = [...(e.restringidosDiaPar as number[]), ...(e.restringidosDiaImpar as number[])];
    expect(todos.sort()).toEqual(DIGITOS);
  });
});

const CONTRATO = new URL('../../contract/pico-y-placa.json', import.meta.url);

describe('GET /v1/pico-y-placa without municipio', () => {
  it('answers the same bytes as the published contract, with no municipio fields', async () => {
    const res = await app.request('/v1/pico-y-placa');
    const texto = await res.text();
    expect(texto).toBe(JSON.stringify(JSON.parse(readFileSync(CONTRATO, 'utf8'))));
    expect(Object.keys(JSON.parse(texto))).toEqual(['ciudad', 'revisado', 'reglas']);
  });

  it('answers Bogotá even when another registry is injected', async () => {
    const otra = createApp({ ...deps, picoYPlaca: [CIUDAD_DE_PRUEBA] });
    const res = await otra.request('/v1/pico-y-placa');
    expect(await res.json()).toEqual(PICO_Y_PLACA);
  });
});

const conPrueba = createApp({ ...deps, picoYPlaca: [...CONJUNTOS_PICO_Y_PLACA, CIUDAD_DE_PRUEBA] });

describe('GET /v1/pico-y-placa?municipio=', () => {
  it('answers Bogotá for 11001 with its municipio and municipios, cached for a day', async () => {
    const res = await app.request('/v1/pico-y-placa?municipio=11001');
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=86400');
    expect(await res.json()).toEqual({
      ...PICO_Y_PLACA,
      municipio: '11001',
      municipios: ['11001'],
    });
  });

  it.each([
    ['the main town', '00001'],
    ['another town of the same set', '00002'],
  ])('answers the set that covers %s', async (_caso, municipio) => {
    const res = await conPrueba.request(`/v1/pico-y-placa?municipio=${municipio}`);
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=86400');
    expect(await res.json()).toEqual(CIUDAD_DE_PRUEBA);
  });

  it('serves dia-fijo, franjas and vigenteHasta as written', async () => {
    const body = await (await conPrueba.request('/v1/pico-y-placa?municipio=00001')).json();
    expect(body.reglas[0]).toEqual({
      vehiculo: 'particular',
      vigenteDesde: '2026-07-01',
      vigenteHasta: '2026-12-31',
      fuente: {
        nombre: 'Decreto de prueba 1 de 2026, artículos 1 y 2',
        url: 'https://example.com/decreto-de-prueba-1-de-2026.pdf',
      },
      horario: {
        dias: [1, 2, 3, 4, 5],
        franjas: [
          { desde: '07:00', hasta: '08:30' },
          { desde: '11:30', hasta: '14:30' },
          { desde: '17:30', hasta: '19:30' },
        ],
      },
      esquema: {
        tipo: 'dia-fijo',
        festivos: 'sin-medida',
        digito: 'ultimo',
        porDia: { '1': [1, 2], '2': [3, 4], '3': [5, 6], '4': [7, 8], '5': [9, 0] },
      },
    });
    expect(body.reglas[1].esquema.digito).toBe('primero');
  });

  it.each([
    ['empty', ''],
    ['four digits', '1100'],
    ['six digits', '110011'],
    ['letters', 'bogot'],
    ['a name', 'Bogotá'],
  ])('answers 400 municipio_invalido when municipio is %s', async (_caso, municipio) => {
    const res = await app.request(`/v1/pico-y-placa?municipio=${encodeURIComponent(municipio)}`);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'municipio_invalido' });
  });

  it('answers 404 sin_datos for a valid town without rules', async () => {
    const res = await app.request('/v1/pico-y-placa?municipio=05001');
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'sin_datos' });
  });

  it('never serves the test town in production', async () => {
    const res = await app.request('/v1/pico-y-placa?municipio=00001');
    expect(res.status).toBe(404);
  });
});

describe('Cúcuta (Decreto 0212 de 2024)', () => {
  it.each([
    '54001',
    '54261',
    '54405',
    '54874',
  ])('answers %s with the metro area rules for cars and motorcycles from the decree', async (municipio) => {
    const res = await app.request(`/v1/pico-y-placa?municipio=${municipio}`);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.ciudad).toBe('Cúcuta');
    expect(body.municipio).toBe('54001');
    expect(body.municipios).toEqual(['54001', '54261', '54405', '54874']);
    expect(body.reglas.map((r: ReglaMunicipal) => r.vehiculo)).toEqual(['particular', 'moto']);
    for (const r of body.reglas as ReglaMunicipal[]) {
      expect(r.vigenteDesde).toBe('2024-04-26');
      expect(r.vigenteHasta).toBeUndefined();
      expect(r.fuente.url).toBe(
        'https://cucuta.gov.co/wp-content/uploads/2024/04/DTO.-0212-2024.pdf',
      );
      expect(r.fuente.nombre).toMatch(
        /^Decreto 0212 de 2024 de San José de Cúcuta, artículos tercero, cuarto/,
      );
      expect(r.horario).toEqual({
        dias: [1, 2, 3, 4, 5],
        franjas: [
          { desde: '07:00', hasta: '08:30' },
          { desde: '11:30', hasta: '14:30' },
          { desde: '17:30', hasta: '19:30' },
        ],
      });
      expect(r.esquema).toEqual({
        tipo: 'dia-fijo',
        festivos: 'sin-medida',
        digito: 'ultimo',
        porDia: { '1': [1, 2], '2': [3, 4], '3': [5, 6], '4': [7, 8], '5': [9, 0] },
      });
    }
  });
});

describe('GET /v1/pico-y-placa/ciudades', () => {
  it('lists every covered town with its city, sorted by city then code, cached for a day', async () => {
    const res = await conPrueba.request('/v1/pico-y-placa/ciudades');
    expect(res.status).toBe(200);
    expect(res.headers.get('cache-control')).toBe('public, max-age=86400');
    const { ciudades } = (await res.json()) as {
      ciudades: { municipio: string; ciudad: string }[];
    };
    const esperadas = [...CONJUNTOS_PICO_Y_PLACA, CIUDAD_DE_PRUEBA]
      .flatMap((c) => c.municipios.map((municipio) => ({ municipio, ciudad: c.ciudad })))
      .sort(
        (a, b) => a.ciudad.localeCompare(b.ciudad, 'es') || a.municipio.localeCompare(b.municipio),
      );
    expect(ciudades).toEqual(esperadas);
    expect(ciudades).toContainEqual({ municipio: '11001', ciudad: 'Bogotá' });
    expect(ciudades.filter((c) => c.ciudad === 'Ciudad de prueba')).toEqual([
      { municipio: '00001', ciudad: 'Ciudad de prueba' },
      { municipio: '00002', ciudad: 'Ciudad de prueba' },
    ]);
  });
});

const HORA = /^([01]\d|2[0-3]):[0-5]\d$/;
const FECHA = /^\d{4}-\d{2}-\d{2}$/;
const esFecha = (f: unknown) =>
  typeof f === 'string' && FECHA.test(f) && new Date(`${f}T00:00:00Z`).toISOString().startsWith(f);
const esDigito = (d: unknown) => Number.isInteger(d) && (d as number) >= 0 && (d as number) <= 9;
const esDia = (d: unknown) => Number.isInteger(d) && (d as number) >= 1 && (d as number) <= 7;

function problemasDeRegla(r: ReglaMunicipal, oficial: boolean): string[] {
  const p: string[] = [];
  if (!esFecha(r.vigenteDesde)) p.push('vigenteDesde');
  if (r.vigenteHasta !== undefined && (!esFecha(r.vigenteHasta) || r.vigenteHasta < r.vigenteDesde))
    p.push('vigenteHasta');
  if (!r.fuente.nombre.trim()) p.push('fuente.nombre');
  let url: URL | undefined;
  try {
    url = new URL(r.fuente.url);
  } catch {}
  if (url?.protocol !== 'https:') p.push('fuente.url');
  else if (oficial && !url.hostname.endsWith('.gov.co')) p.push('fuente.url oficial');
  const h = r.horario as Record<string, unknown> | undefined;
  if (h) {
    const dias = h.dias as unknown[];
    if (!dias.length || !dias.every(esDia) || new Set(dias).size !== dias.length) p.push('dias');
    const franjas =
      'franjas' in h
        ? 'desde' in h || 'hasta' in h
          ? null
          : (h.franjas as { desde: string; hasta: string }[])
        : [{ desde: h.desde as string, hasta: h.hasta as string }];
    if (!franjas?.length) p.push('horario');
    else
      franjas.forEach((f, i) => {
        if (!HORA.test(f.desde) || !HORA.test(f.hasta) || f.desde >= f.hasta) p.push('franja');
        if (i > 0 && franjas[i - 1].hasta > f.desde) p.push('franjas solapadas');
      });
  }
  const e = r.esquema;
  if (e.tipo === 'dia-fijo') {
    const dias = Object.entries(e.porDia);
    if (!dias.length) p.push('porDia');
    for (const [dia, digitos] of dias) {
      if (!/^[1-7]$/.test(dia)) p.push(`porDia ${dia}`);
      if (!digitos?.length || !digitos.every(esDigito) || new Set(digitos).size !== digitos.length)
        p.push(`porDia ${dia} digitos`);
    }
  }
  if (
    e.tipo === 'par-impar' &&
    ![...e.restringidosDiaPar, ...e.restringidosDiaImpar].every(esDigito)
  )
    p.push('par-impar');
  if (e.tipo === 'rotacion' && !e.pares.flat().every(esDigito)) p.push('rotacion');
  return p;
}

function problemas(c: ConjuntoPicoYPlaca, oficial: boolean): string[] {
  const p: string[] = [];
  if (!c.ciudad.trim()) p.push('ciudad');
  if (!esFecha(c.revisado)) p.push('revisado');
  if (!c.municipios.every((m) => /^\d{5}$/.test(m))) p.push('municipios');
  if (new Set(c.municipios).size !== c.municipios.length) p.push('municipios repetidos');
  if (!c.municipios.includes(c.municipio)) p.push('municipio');
  if (!c.reglas.length) p.push('reglas');
  for (const r of c.reglas) p.push(...problemasDeRegla(r, oficial));
  return p;
}

describe('registered pico y placa sets', () => {
  it.each(
    CONJUNTOS_PICO_Y_PLACA.map((c) => [c.ciudad, c] as const),
  )('%s is well formed and cites an official https decree', (_ciudad, conjunto) => {
    expect(problemas(conjunto, true)).toEqual([]);
  });

  it('the test town is well formed', () => {
    expect(problemas(CIUDAD_DE_PRUEBA, false)).toEqual([]);
  });

  it('gives every town to one set only', () => {
    const codigos = [...CONJUNTOS_PICO_Y_PLACA, CIUDAD_DE_PRUEBA].flatMap((c) => c.municipios);
    expect(new Set(codigos).size).toBe(codigos.length);
  });

  it('keeps Bogotá first, as 11001, with the rules served without municipio', () => {
    expect(CONJUNTOS_PICO_Y_PLACA[0]).toEqual({
      ...PICO_Y_PLACA,
      municipio: '11001',
      municipios: ['11001'],
    });
  });

  const malo = (cambio: (r: ReglaMunicipal) => unknown, oficial = false) => {
    const regla = structuredClone(CIUDAD_DE_PRUEBA.reglas[0]);
    cambio(regla);
    return problemasDeRegla(regla, oficial);
  };

  it.each([
    [
      'a weekday key 8',
      (r: ReglaMunicipal) => Object.assign(r.esquema, { porDia: { 8: [1] } }),
      'porDia 8',
    ],
    [
      'digit 10',
      (r: ReglaMunicipal) => Object.assign(r.esquema, { porDia: { 1: [10] } }),
      'porDia 1 digitos',
    ],
    [
      'a digit twice on one day',
      (r: ReglaMunicipal) => Object.assign(r.esquema, { porDia: { 1: [1, 1] } }),
      'porDia 1 digitos',
    ],
    [
      'franjas out of order',
      (r: ReglaMunicipal) =>
        Object.assign(r, {
          horario: {
            dias: [1],
            franjas: [
              { desde: '11:00', hasta: '12:00' },
              { desde: '07:00', hasta: '08:00' },
            ],
          },
        }),
      'franjas solapadas',
    ],
    [
      'overlapping franjas',
      (r: ReglaMunicipal) =>
        Object.assign(r, {
          horario: {
            dias: [1],
            franjas: [
              { desde: '07:00', hasta: '09:00' },
              { desde: '08:30', hasta: '10:00' },
            ],
          },
        }),
      'franjas solapadas',
    ],
    [
      'a 24:00 hour',
      (r: ReglaMunicipal) =>
        Object.assign(r, { horario: { dias: [1], desde: '06:00', hasta: '24:00' } }),
      'franja',
    ],
    [
      'franjas and desde together',
      (r: ReglaMunicipal) =>
        Object.assign(r, {
          horario: {
            dias: [1],
            desde: '06:00',
            hasta: '07:00',
            franjas: [{ desde: '07:00', hasta: '08:00' }],
          },
        }),
      'horario',
    ],
    [
      'vigenteHasta before vigenteDesde',
      (r: ReglaMunicipal) => Object.assign(r, { vigenteHasta: '2026-06-30' }),
      'vigenteHasta',
    ],
    [
      'an empty decree name',
      (r: ReglaMunicipal) => Object.assign(r, { fuente: { nombre: ' ', url: r.fuente.url } }),
      'fuente.nombre',
    ],
    [
      'an http URL',
      (r: ReglaMunicipal) =>
        Object.assign(r, { fuente: { nombre: 'x', url: 'http://example.com' } }),
      'fuente.url',
    ],
  ])('the well-formedness check rejects %s', (_caso, cambio, problema) => {
    expect(malo(cambio)).toContain(problema);
  });

  it('the well-formedness check rejects a non-official URL for a production set', () => {
    expect(malo(() => undefined, true)).toContain('fuente.url oficial');
  });
});

describe('rule types', () => {
  it('refuse invalid rules at compile time', () => {
    const franja = { desde: '07:00', hasta: '08:00' } as const;
    const horarios: ReglaMunicipal['horario'][] = [
      // @ts-expect-error a horario has desde and hasta or franjas, never both
      { dias: [1], desde: '06:00', hasta: '07:00', franjas: [franja] },
      // @ts-expect-error 24:00 is not a time of day
      { dias: [1], desde: '06:00', hasta: '24:00' },
      // @ts-expect-error there is no weekday 8
      { dias: [8], franjas: [franja] },
      // @ts-expect-error franjas needs at least one window
      { dias: [1], franjas: [] },
    ];
    const porDia: EsquemaDiaFijo['porDia'][] = [
      // @ts-expect-error there is no digit 10
      { 1: [10] },
      // @ts-expect-error there is no weekday 8
      { 8: [1] },
    ];
    const fuente: ReglaMunicipal['fuente'] = {
      nombre: 'x',
      // @ts-expect-error the decree URL must be https
      url: 'http://example.com',
    };
    expect([horarios.length, porDia.length, fuente.nombre]).toEqual([4, 2, 'x']);
  });
});
