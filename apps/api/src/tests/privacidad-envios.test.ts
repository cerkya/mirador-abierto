import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { webConfigDe } from '../web/config.js';
import { ACTUALIZACION, SECCIONES } from '../web/privacidad-texto.js';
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

function app() {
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
    now: () => new Date('2026-12-14T12:00:00Z'),
    web: webConfigDe({ PUBLIC_BASE_URL: 'https://mirador.example' }),
  });
}

const frases = SECCIONES.flatMap((s) => s.bloques.flat()).flatMap((p) => p.split(/(?<=[.;])\s+/));
const seccion = (n: number) => (SECCIONES[n - 1]?.bloques.flat() ?? []).join(' ');

async function visible(): Promise<string> {
  const body = await (await app().request('/privacidad')).text();
  return body
    .replace(/<script[\s\S]*?<\/script>/g, '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/\s+/g, ' ');
}

describe('GET /privacidad, what leaves the phone for buses and bike lanes', () => {
  it('names the stop code and, for where a bus is, the route code in section 4', async () => {
    expect(SECCIONES[3]?.titulo).toBe('4. Lo que sale de tu teléfono');
    expect(seccion(4)).toContain('el código de los paraderos más cercanos');
    expect(seccion(4)).toContain(
      'Si pides ver dónde va un bus, también enviamos el código de su ruta.',
    );
    expect(await visible()).toContain(
      'Si pides ver dónde va un bus, también enviamos el código de su ruta.',
    );
  });

  it('never says only the stop code is sent without naming the route code', () => {
    for (const frase of frases.filter((f) => /\bsolo enviamos\b/i.test(f)))
      expect(frase).toContain('el código de su ruta');
  });

  it('lists the bike lanes among the public lists kept on the phone and sends no location', async () => {
    expect(seccion(3)).toMatch(/Listas públicas descargadas \([^)]*\bciclorrutas\b[^)]*\)/);
    expect(seccion(4)).toContain('No enviamos tu ubicación');
    expect(await visible()).toContain('ciclorrutas');
  });

  it('carries the date of the change', async () => {
    expect(ACTUALIZACION).toBe('Última actualización: 14 de diciembre de 2026');
    expect(await visible()).toContain('14 de diciembre de 2026');
  });
});
