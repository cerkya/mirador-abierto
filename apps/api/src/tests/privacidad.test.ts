import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { webConfigDe } from '../web/config.js';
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
    now: () => new Date('2026-12-01T12:00:00Z'),
    web: webConfigDe({ PUBLIC_BASE_URL: 'https://mirador.example' }),
  });
}

describe('GET /privacidad', () => {
  it('serves the public policy as HTML with the shell headers', async () => {
    const res = await app().request('/privacidad');
    const body = await res.text();
    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('text/html');
    expect(res.headers.get('cache-control')).toBe('public, max-age=300');
    expect(res.headers.get('x-frame-options')).toBe('DENY');
    expect(res.headers.get('content-security-policy')).toContain("default-src 'self'");
    expect(body).toContain('Política de privacidad de Mirador');
    expect(body).toContain('datos@cerkya.com');
    expect(body).toContain('netcup GmbH');
    expect(body).toContain('14 de diciembre de 2026');
    expect(body).toContain('enviamos el código del paradero, no tu ubicación');
    expect(body).toContain('el código de su ruta');
    expect(body).toContain('ciclorrutas');
    expect(body).toContain('tile.openstreetmap.org');
    expect(body).toContain('<a href="mailto:datos@cerkya.com">');
    expect(body).toContain('<a href="mailto:soporte@cerkya.com">');
    expect(body).toContain('<h2>4. Lo que sale de tu teléfono</h2>');
    expect(body).toContain('proveedor de alojamiento y Cloudflare');
    expect(body).toContain('esta instalación está activa');
    expect(body).toContain('sin el número de instalación ni la dirección IP');
  });

  it('has no placeholder brackets in the visible text', async () => {
    const body = await (await app().request('/privacidad')).text();
    const visible = body.replace(/<script[\s\S]*?<\/script>/g, '').replace(/<[^>]*>/g, '');
    expect(visible).not.toContain('[');
    expect(visible).not.toContain(']');
  });

  it('links to the policy from the shared footer and keeps /ver working', async () => {
    const res = await app().request('/ver/');
    const body = await res.text();
    expect(res.status).toBe(200);
    expect(body).toContain('href="/privacidad"');
    expect((await app().request('/ver/nada')).status).toBe(404);
  });
});
