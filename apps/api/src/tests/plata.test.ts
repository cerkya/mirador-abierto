import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { createCachePlata, MAX_ENTRADAS } from '../plata/cache.js';
import { anioBogota, parseConsultaPlata } from '../plata/consulta.js';
import { armarPlata } from '../plata/plata.js';
import type { ConsultaPlata, PlataDeps } from '../plata/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { conPlata, datosPlata, IMPORTADO_SECOP, mayorCrudo } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const AHORA = new Date('2026-11-30T12:00:00Z');

function appWith(plata: PlataDeps) {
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
    plata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    now: () => AHORA,
  });
}

describe('parseConsultaPlata', () => {
  it('reads a town prefix without accents and defaults to the current year', () => {
    expect(parseConsultaPlata({ ciudad: ' Ibagué ' }, AHORA)).toEqual({
      ciudad: 'IBAGUE',
      anio: 2026,
    });
  });

  it('accepts the current and the previous year', () => {
    expect(parseConsultaPlata({ ciudad: 'Cali', anio: '2026' }, AHORA)?.anio).toBe(2026);
    expect(parseConsultaPlata({ ciudad: 'Cali', anio: '2025' }, AHORA)?.anio).toBe(2025);
  });

  it('uses the calendar of Bogota', () => {
    const ano_nuevo_utc = new Date('2027-01-01T03:00:00Z');
    expect(anioBogota(ano_nuevo_utc)).toBe(2026);
    expect(parseConsultaPlata({ ciudad: 'Cali', anio: '2027' }, ano_nuevo_utc)).toBeNull();
    expect(parseConsultaPlata({ ciudad: 'Cali' }, new Date('2027-01-01T05:00:00Z'))?.anio).toBe(
      2027,
    );
  });

  it.each([
    { ciudad: 'Cali', anio: '2024' },
    { ciudad: 'Cali', anio: '2027' },
    { ciudad: 'Cali', anio: '' },
    { ciudad: 'Cali', anio: '2026.5' },
    { ciudad: 'Cali', anio: 'abc' },
    { ciudad: 'Cali', anio: '+2026' },
    {},
    { anio: '2026' },
    { ciudad: 'Bo' },
    { ciudad: '123' },
    { ciudad: 'x'.repeat(61) },
  ])('rejects %j', (query) => {
    expect(parseConsultaPlata(query, AHORA)).toBeNull();
  });
});

describe('armarPlata', () => {
  it('rounds amounts and cleans text', () => {
    expect(armarPlata(datosPlata(), 2026)).toEqual({
      plata: {
        ciudad: 'Ibagué',
        departamento: 'Tolima',
        anio: 2026,
        total: 693709121468,
        contratos: 9413,
        porTipo: [{ tipo: 'Prestación de servicios', total: 11, contratos: 3 }],
        porEntidad: [{ entidad: 'ALCALDIA DE IBAGUE', total: 10, contratos: 3 }],
        mayores: [
          {
            id: 'CO1.PCCNTR.1',
            objeto: 'CONSTRUCCION DE LA VIA',
            entidad: 'ALCALDIA DE IBAGUE',
            contratista: 'SIPCO SAS',
            valor: 1501,
            firma: '2026-03-01',
            url: 'https://community.secop.gov.co/x',
          },
        ],
      },
      otras: ['Ibagué rural'],
    });
  });

  it('answers null when no town matches', () => {
    expect(armarPlata(null, 2026)).toEqual({ plata: null, otras: [] });
  });

  it('drops junk amounts, odd links and rows with no description', () => {
    const { plata } = armarPlata(
      datosPlata({
        total: null,
        departamento: ' ',
        porTipo: [{ nombre: null, total: 'No definido', contratos: 2 }],
        porEntidad: [{ nombre: '  ', total: null, contratos: 1 }],
        mayores: [
          mayorCrudo({
            objeto_del_contrato: ' ',
            urlproceso: 'http://x',
            nombre_entidad: null,
            proveedor_adjudicado: null,
            fecha_de_firma: null,
          }),
          mayorCrudo({ id_contrato: 'CO1.PCCNTR.2', valor_del_contrato: '1e9' }),
          mayorCrudo({
            id_contrato: 'CO1.PCCNTR.3',
            objeto_del_contrato: null,
            descripcion_del_proceso: null,
          }),
        ],
      }),
      2026,
    );
    expect(plata).toMatchObject({
      total: 0,
      departamento: null,
      porTipo: [{ tipo: 'Sin definir', total: 0, contratos: 2 }],
      porEntidad: [{ entidad: null, total: 0, contratos: 1 }],
      mayores: [
        {
          id: 'CO1.PCCNTR.1',
          objeto: 'CONTRATAR LA VIA',
          entidad: null,
          contratista: null,
          firma: null,
          url: null,
        },
      ],
    });
  });
});

describe('GET /v1/plata', () => {
  it('summarises the money of a town', async () => {
    const vistas: ConsultaPlata[] = [];
    const res = await appWith(conPlata(datosPlata(), vistas)).request(
      '/v1/plata?ciudad=Ibagu%C3%A9&anio=2025',
    );
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.plata).toMatchObject({ ciudad: 'Ibagué', anio: 2025, total: 693709121468 });
    expect(body.otras).toEqual(['Ibagué rural']);
    expect(vistas).toEqual([{ ciudad: 'IBAGUE', anio: 2025 }]);
  });

  it('defaults to the current year', async () => {
    const vistas: ConsultaPlata[] = [];
    await appWith(conPlata(datosPlata(), vistas)).request('/v1/plata?ciudad=Cali');
    expect(vistas).toEqual([{ ciudad: 'CALI', anio: 2026 }]);
  });

  it('answers a null summary when no town matches', async () => {
    const res = await appWith(conPlata(null)).request('/v1/plata?ciudad=Zzzz');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ plata: null, otras: [] });
  });

  it.each([
    '/v1/plata?ciudad=B',
    '/v1/plata?ciudad=Cali&anio=2024',
    '/v1/plata',
  ])('rejects %s', async (path) => {
    const vistas: ConsultaPlata[] = [];
    const res = await appWith(conPlata(datosPlata(), vistas)).request(path);
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
    expect(vistas).toEqual([]);
  });

  it('answers 503 when the database fails', async () => {
    const res = await appWith({
      version: async () => null,
      resumir: async () => {
        throw new Error('down');
      },
    }).request('/v1/plata?ciudad=Cali');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'plata_unavailable' });
  });
});

describe('GET /v1/plata cache', () => {
  function contado(version: () => Promise<Date | null> = async () => IMPORTADO_SECOP) {
    const vistas: ConsultaPlata[] = [];
    const deps: PlataDeps = {
      version,
      resumir: async (consulta) => {
        vistas.push(consulta);
        return datosPlata({ ciudad: consulta.ciudad });
      },
    };
    return { vistas, app: appWith(deps) };
  }

  it('answers a repeated town and year from memory with the same body', async () => {
    const { vistas, app } = contado();
    const a = await app.request('/v1/plata?ciudad=Ibagu%C3%A9');
    const b = await app.request('/v1/plata?ciudad=ibague&anio=2026');
    expect(a.status).toBe(200);
    expect(b.status).toBe(200);
    expect(await b.json()).toEqual(await a.json());
    expect(vistas).toEqual([{ ciudad: 'IBAGUE', anio: 2026 }]);
  });

  it('keeps a separate answer per town and per year', async () => {
    const { vistas, app } = contado();
    await app.request('/v1/plata?ciudad=Cali');
    await app.request('/v1/plata?ciudad=Cali&anio=2025');
    await app.request('/v1/plata?ciudad=Pasto');
    expect(vistas.map((v) => `${v.ciudad}:${v.anio}`)).toEqual([
      'CALI:2026',
      'CALI:2025',
      'PASTO:2026',
    ]);
  });

  it('asks again after the next successful SECOP import', async () => {
    let version: Date | null = IMPORTADO_SECOP;
    const { vistas, app } = contado(async () => version);
    await app.request('/v1/plata?ciudad=Cali');
    await app.request('/v1/plata?ciudad=Cali');
    version = new Date('2026-11-30T05:00:00Z');
    await app.request('/v1/plata?ciudad=Cali');
    await app.request('/v1/plata?ciudad=Cali');
    expect(vistas).toHaveLength(2);
  });

  it('never caches an answer before the first import', async () => {
    const sinImportar = contado(async () => null);
    await sinImportar.app.request('/v1/plata?ciudad=Cali');
    await sinImportar.app.request('/v1/plata?ciudad=Cali');
    expect(sinImportar.vistas).toHaveLength(2);
  });

  it('answers 503 when the import history cannot be read', async () => {
    const { app } = contado(async () => {
      throw new Error('down');
    });
    const res = await app.request('/v1/plata?ciudad=Cali');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'plata_unavailable' });
  });

  it('shares one query between simultaneous identical requests', async () => {
    const { vistas, app } = contado();
    await Promise.all([1, 2, 3].map(() => app.request('/v1/plata?ciudad=Cali')));
    expect(vistas).toHaveLength(1);
  });

  it('caches an unknown town as null too', async () => {
    const vistas: ConsultaPlata[] = [];
    const app = appWith({
      version: async () => IMPORTADO_SECOP,
      resumir: async (c) => {
        vistas.push(c);
        return null;
      },
    });
    const a = await app.request('/v1/plata?ciudad=Nowhere');
    const b = await app.request('/v1/plata?ciudad=Nowhere');
    expect(await a.json()).toEqual({ plata: null, otras: [] });
    expect(await b.json()).toEqual({ plata: null, otras: [] });
    expect(vistas).toHaveLength(1);
  });
});

describe('createCachePlata bound', () => {
  it('holds at most MAX_ENTRADAS answers', async () => {
    const vistas: string[] = [];
    const cache = createCachePlata({
      version: async () => IMPORTADO_SECOP,
      resumir: async (c) => {
        vistas.push(c.ciudad);
        return null;
      },
    });
    for (let i = 0; i < MAX_ENTRADAS + 5; i++) await cache({ ciudad: `T${i}`, anio: 2026 });
    expect(vistas).toHaveLength(MAX_ENTRADAS + 5);
    await cache({ ciudad: `T${MAX_ENTRADAS + 4}`, anio: 2026 });
    expect(vistas).toHaveLength(MAX_ENTRADAS + 5);
    await cache({ ciudad: 'T0', anio: 2026 });
    expect(vistas).toHaveLength(MAX_ENTRADAS + 6);
  });
});
