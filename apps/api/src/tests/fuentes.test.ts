import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { CATALOG } from '../sources/catalog.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const finished = new Date('2026-11-29T05:00:00.000Z');

function app(runs = new Map([['rues-c82u-588k', { finishedAt: finished, rows: 1234 }]])) {
  return createApp({
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => runs,
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
  });
}

describe('GET /v1/fuentes', () => {
  it('lists every catalog source with its URL and licence', async () => {
    const res = await app().request('/v1/fuentes');
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.fuentes).toHaveLength(CATALOG.length);
    for (const f of body.fuentes) {
      expect(f.url).toMatch(/^https:\/\//);
      expect(f).toHaveProperty('licencia');
      expect(f).toHaveProperty('entidad');
    }
  });

  it('adds the last successful import and its row count', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const rues = body.fuentes.find((f: { id: string }) => f.id === 'rues-c82u-588k');
    expect(rues.ultimaImportacion).toBe('2026-11-29T05:00:00.000Z');
    expect(rues.filas).toBe(1234);
  });

  it('shows null for a source never imported', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const secop = body.fuentes.find((f: { id: string }) => f.id === 'secop-ii-jbjy-vk9h');
    expect(secop.ultimaImportacion).toBeNull();
    expect(secop.filas).toBeNull();
  });

  it('lists the two TransMilenio stop layers under CC BY 4.0 with the required citation', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const ids = ['transmilenio-paraderos-zonales', 'transmilenio-estaciones-troncales'];
    for (const id of ids) {
      const f = body.fuentes.find((x: { id: string }) => x.id === id);
      expect(f.licencia).toBe('CC BY 4.0');
      expect(f.entidad).toBe('TRANSMILENIO S.A.');
      expect(f.atribucion).toBe('Fuente: TRANSMILENIO S.A: www.transmilenio.gov.co');
      expect(f.ultimaImportacion).toBeNull();
    }
  });

  it('lists the hourly RMCAB air readings and the Bogotá wifi layer', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const aire = body.fuentes.find((f: { id: string }) => f.id === 'rmcab-aire');
    expect(aire).toEqual({
      id: 'rmcab-aire',
      nombre: 'Red de Monitoreo de Calidad del Aire de Bogotá (RMCAB)',
      entidad: 'Secretaría Distrital de Ambiente',
      url: 'https://rmcab.ambientebogota.gov.co/',
      licencia: null,
      frecuencia: 'horaria',
      ultimaImportacion: null,
      filas: null,
    });
    const wifi = body.fuentes.find((f: { id: string }) => f.id === 'bogota-zonas-wifi');
    expect(wifi.licencia).toBe('CC BY 4.0');
    expect(wifi.frecuencia).toBe('nocturna');
  });

  it('lists the OpenStreetMap places weekly under ODbL 1.0 with its attribution', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const osm = body.fuentes.find((f: { id: string }) => f.id === 'osm-lugares-bogota');
    expect(osm).toEqual({
      id: 'osm-lugares-bogota',
      nombre: 'Lugares de Bogotá y Soacha (OpenStreetMap)',
      entidad: 'Colaboradores de OpenStreetMap',
      url: 'https://www.openstreetmap.org/copyright',
      licencia: 'ODbL 1.0',
      atribucion: '© colaboradores de OpenStreetMap',
      frecuencia: 'semanal',
      ultimaImportacion: null,
      filas: null,
    });
  });

  it('lists the IDU bike lane network of Bogotá nightly under CC BY 4.0', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const red = body.fuentes.find((f: { id: string }) => f.id === 'bogota-red-biciusuarios');
    expect(red).toEqual({
      id: 'bogota-red-biciusuarios',
      nombre: 'Red Biciusuarios de Bogotá D.C. (ciclorrutas)',
      entidad: 'Instituto de Desarrollo Urbano (IDU)',
      url: 'https://datosabiertos.bogota.gov.co/dataset/red-biciusuarios-bogota-d-c',
      licencia: 'CC BY 4.0',
      frecuencia: 'nocturna',
      ultimaImportacion: null,
      filas: null,
    });
  });

  it('lists each wifi dataset outside Bogotá with its publisher and licence', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const wifi = body.fuentes
      .filter((f: { id: string }) => f.id.endsWith('-zonas-wifi') && f.id !== 'bogota-zonas-wifi')
      .map((f: { id: string; entidad: string; licencia: string | null; url: string }) => [
        f.id,
        f.entidad,
        f.licencia,
        f.url,
      ]);
    expect(wifi).toEqual([
      [
        'pereira-zonas-wifi',
        'Alcaldía de Pereira',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/ffwn-j5cw',
      ],
      [
        'bucaramanga-zonas-wifi',
        'Alcaldía de Bucaramanga',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/9n9m-2dqq',
      ],
      [
        'cali-zonas-wifi',
        'Alcaldía de Santiago de Cali',
        null,
        'https://datos.cali.gov.co/dataset/informacion-general-de-zonas-wi-fi-de-cali',
      ],
      [
        'zipaquira-zonas-wifi',
        'Alcaldía de Zipaquirá',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/2seq-65bi',
      ],
      [
        'acacias-zonas-wifi',
        'Alcaldía de Acacías',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/r7mn-ty3w',
      ],
      [
        'itagui-zonas-wifi',
        'Alcaldía de Itagüí',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/qa8v-6ivg',
      ],
      [
        'ibague-zonas-wifi',
        'Alcaldía de Ibagué',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/wtm6-uphs',
      ],
      [
        'puerto-gaitan-zonas-wifi',
        'Alcaldía de Puerto Gaitán',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/9m8p-xnb2',
      ],
      [
        'valle-del-cauca-zonas-wifi',
        'Gobernación de Valle del Cauca',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/8zhi-vkbj',
      ],
      [
        'risaralda-zonas-wifi',
        'Gobernación de Risaralda',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/52st-rqi9',
      ],
      [
        'casanare-zonas-wifi',
        'Gobernación de Casanare',
        'CC BY-SA 4.0',
        'https://www.datos.gov.co/d/hvbw-s5i3',
      ],
    ]);
  });

  it('keeps the existing sources without an attribution field', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const rues = body.fuentes.find((f: { id: string }) => f.id === 'rues-c82u-588k');
    expect(rues.licencia).toBe('CC BY-SA 4.0');
    expect(rues).not.toHaveProperty('atribucion');
  });

  it('answers 503 when the import history cannot be read', async () => {
    const broken = createApp({
      precios: sinPrecios,
      wifi: sinWifi,
      activas: sinActivas,
      version: 't',
      checkDb: async () => true,
      latestRuns: async () => {
        throw new Error('db down');
      },
      aire: sinAire,
      clinicas: sinClinicas,
      empresas: sinEmpresas,
      medicamentos: sinMedicamentos,
      obras: sinObras,
      paraderos: sinParaderos,
      plata: sinPlata,
    });
    const res = await broken.request('/v1/fuentes');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'fuentes_unavailable' });
  });
});

describe('catalog', () => {
  it('lists the four company check datasets with their Socrata page', () => {
    const urls = Object.fromEntries(CATALOG.map((s) => [s.id, s.url]));
    expect(urls).toMatchObject({
      'supersolidaria-kg2d-yfyg': 'https://www.datos.gov.co/d/kg2d-yfyg',
      'fogacoop-atd2-5jyz': 'https://www.datos.gov.co/d/atd2-5jyz',
      'fogafin-j54b-d3i3': 'https://www.datos.gov.co/d/j54b-d3i3',
      'sic-73dx-n59j': 'https://www.datos.gov.co/d/73dx-n59j',
    });
  });

  it('has unique ids', () => {
    const ids = CATALOG.map((s) => s.id);
    expect(new Set(ids).size).toBe(ids.length);
  });

  it('lists the REPS sedes of the Ministerio de Salud under CC BY-SA 4.0', async () => {
    const body = await (await app().request('/v1/fuentes')).json();
    const reps = body.fuentes.find((f: { id: string }) => f.id === 'reps-c36g-9fc2');
    expect(reps).toMatchObject({
      nombre: 'Registro Especial de Prestadores de Servicios de Salud (REPS), sedes',
      entidad: 'Ministerio de Salud y Protección Social',
      url: 'https://www.datos.gov.co/d/c36g-9fc2',
      licencia: 'CC BY-SA 4.0',
      frecuencia: 'nocturna',
    });
  });
});
