import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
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

const deps = {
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

describe('pico-y-placa edge probes', () => {
  it('400 and 404 carry no cache header', async () => {
    for (const q of ['municipio=bogota', 'municipio=', 'municipio=05001', 'municipio=5400']) {
      const res = await app.request(`/v1/pico-y-placa?${q}`);
      expect(res.status, q).toBe(q === 'municipio=05001' ? 404 : 400);
      expect(res.headers.get('cache-control'), q).toBeNull();
      expect(await res.json(), q).toEqual(
        q === 'municipio=05001' ? { error: 'sin_datos' } : { error: 'municipio_invalido' },
      );
    }
  });

  it('extra query params do not break the answer', async () => {
    const res = await app.request('/v1/pico-y-placa?municipio=54001&x=1');
    expect(res.status).toBe(200);
    expect((await res.json()).ciudad).toBe('Cúcuta');
  });

  it('municipio with whitespace or signs is 400, never a town', async () => {
    for (const q of ['municipio=54001%20', 'municipio=%2B54001', 'municipio=-54001']) {
      const res = await app.request(`/v1/pico-y-placa?${q}`);
      expect(res.status, q).toBe(400);
    }
  });

  it('the Cúcuta windows carry the decree hours in order', async () => {
    const body: {
      municipio: string;
      municipios: string[];
      reglas: {
        vehiculo: string;
        vigenteHasta?: string;
        fuente: { url: string };
        esquema: { tipo: string; digito: string; porDia: Record<string, number[]> };
        horario: { franjas: { desde: string; hasta: string }[] };
      }[];
    } = await (await app.request('/v1/pico-y-placa?municipio=54405')).json();
    expect(body.municipio).toBe('54001');
    expect(body.municipios).toContain('54405');
    expect(body.reglas.map((r) => r.vehiculo)).toEqual(['particular', 'moto']);
    expect(body.reglas.some((r) => r.vehiculo === 'taxi')).toBe(false);
    for (const r of body.reglas) {
      expect(r.horario.franjas.map((f) => `${f.desde}-${f.hasta}`)).toEqual([
        '07:00-08:30',
        '11:30-14:30',
        '17:30-19:30',
      ]);
      expect(r.esquema.digito).toBe('ultimo');
      expect(r.esquema.porDia['5']).toEqual([9, 0]);
      expect(Object.keys(r.esquema.porDia)).toEqual(['1', '2', '3', '4', '5']);
      expect(r.vigenteHasta).toBeUndefined();
      expect(r.fuente.url.startsWith('https://cucuta.gov.co/')).toBe(true);
    }
  });
});
