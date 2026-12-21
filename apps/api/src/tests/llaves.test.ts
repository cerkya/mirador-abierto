import { createHash } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { limiteAnonimo } from '../llaves/anonimos.js';
import { leerTokenInterno } from '../llaves/interno.js';
import { generarLlave, hashLlave } from '../llaves/llave.js';
import type { LlavesDeps } from '../llaves/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { llavesFalsas } from './llaves-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function armar(
  llaves: LlavesDeps | undefined,
  reloj: { ahora: Date },
  extra: Partial<AppDeps> = {},
) {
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
    now: () => reloj.ahora,
    llaves,
    ...extra,
  });
}

const bearer = (llave: string) => ({ headers: { Authorization: `Bearer ${llave}` } });

describe('generarLlave', () => {
  it('makes a mir_live_ key from 32 random bytes and keeps only its SHA-256', () => {
    const a = generarLlave();
    const b = generarLlave();
    expect(a.llave).toMatch(/^mir_live_[A-Za-z0-9_-]{43}$/);
    expect(a.llave).not.toBe(b.llave);
    expect(a.hash).toEqual(createHash('sha256').update(a.llave).digest());
    expect(a.hash).toHaveLength(32);
    expect(hashLlave(a.llave)).toEqual(a.hash);
    expect(a.prefijo).toBe(a.llave.slice(0, 15));
  });
});

describe('API keys on /v1', () => {
  it('serves keyless app calls past any key limit and never touches the key store', async () => {
    const llaves = llavesFalsas();
    llaves.emitir({ porMinuto: 1, cuotaDiaria: 1 });
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    for (let i = 0; i < 30; i++) {
      const res = await app.request('/v1/precios');
      expect(res.status).toBe(200);
      expect(res.headers.get('Retry-After')).toBeNull();
    }
    expect(llaves.llamadas).toBe(0);
    expect(llaves.usos).toEqual([]);
  });

  it('serves keyless calls when no key store is wired, as before', async () => {
    const app = armar(undefined, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/v1/precios');
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
  });

  it('serves a valid key and counts the route template, never the path or query', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const precios = await app.request('/v1/precios', bearer(llave));
    expect(precios.status).toBe(200);
    expect(await precios.json()).toEqual({ fecha: null, fuente: 'corabastos-boletin', items: [] });
    await app.request('/v1/empresas/900123456?secreto=abc', bearer(llave));
    expect(llaves.usos).toEqual([
      { id, dia: '2026-11-30', ruta: '/v1/precios' },
      { id, dia: '2026-11-30', ruta: '/v1/empresas/:nit' },
    ]);
    expect(JSON.stringify(llaves.usos)).not.toMatch(/900123456|secreto|abc/);
    expect(llaves.dias.get(`${id}:2026-11-30`)).toBe(2);
  });

  it('guards /v1 itself and counts it once', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir({ porMinuto: 1 });
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    expect((await app.request('/v1', bearer(llave))).status).toBe(200);
    expect(llaves.usos).toEqual([{ id, dia: '2026-11-30', ruta: '/v1' }]);
    expect((await app.request('/v1', { headers: { Authorization: 'Bearer x' } })).status).toBe(401);
  });

  it('accepts the Bearer scheme in any letter case', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/v1/precios', { headers: { Authorization: `bearer ${llave}` } });
    expect(res.status).toBe(200);
  });

  it('counts an unknown /v1 path under one fixed bucket', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/v1/no-existe/900123456', bearer(llave));
    expect(res.status).toBe(404);
    expect(llaves.usos).toEqual([{ id, dia: '2026-11-30', ruta: 'not_found' }]);
  });

  it.each([
    ['an unknown key', () => `Bearer ${generarLlave().llave}`],
    ['a key without the prefix', () => `Bearer ${'a'.repeat(52)}`],
    ['a short key', () => 'Bearer mir_live_abc'],
    ['a key with extra text', () => `Bearer ${generarLlave().llave} x`],
    ['an empty Bearer', () => 'Bearer '],
    ['another scheme', () => `Basic ${generarLlave().llave}`],
    ['a bare key', () => generarLlave().llave],
  ])('rejects %s with 401 api_key_invalida and never falls back to anonymous', async (_, header) => {
    const llaves = llavesFalsas();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/v1/precios', { headers: { Authorization: header() } });
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: 'api_key_invalida' });
    expect(res.headers.get('WWW-Authenticate')).toBe('Bearer');
    expect(llaves.usos).toEqual([]);
    expect(llaves.dias.size).toBe(0);
  });

  it('rejects a malformed header without reading the key store', async () => {
    const llaves = llavesFalsas();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    await app.request('/v1/precios', { headers: { Authorization: 'Bearer mir_live_abc' } });
    expect(llaves.llamadas).toBe(0);
  });

  it('rejects a revoked key with the same 401', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ revocada: true });
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({ error: 'api_key_invalida' });
    expect(llaves.usos).toEqual([]);
  });

  it.each([
    'api_key',
    'apikey',
    'API_KEY',
  ])('rejects a key sent in the URL as ?%s, even a valid one', async (nombre) => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const sola = await app.request(`/v1/precios?${nombre}=${llave}`);
    expect(sola.status).toBe(401);
    expect(await sola.json()).toEqual({ error: 'api_key_invalida' });
    const conHeader = await app.request(`/v1/precios?${nombre}=${llave}`, bearer(llave));
    expect(conHeader.status).toBe(401);
    expect(llaves.usos).toEqual([]);
  });

  it('answers 429 limite_excedido past the per-minute limit, with seconds to the next minute', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir({ porMinuto: 2 });
    const reloj = { ahora: new Date('2026-11-30T12:00:20Z') };
    const app = armar(llaves, reloj);
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('40');
    expect(llaves.usos).toHaveLength(2);
    expect(llaves.dias.get(`${id}:2026-11-30`)).toBe(2);
    reloj.ahora = new Date('2026-11-30T12:01:00Z');
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
  });

  it('limits each key on its own', async () => {
    const llaves = llavesFalsas();
    const a = llaves.emitir({ porMinuto: 1 });
    const b = llaves.emitir({ porMinuto: 1 });
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    expect((await app.request('/v1/precios', bearer(a.llave))).status).toBe(200);
    expect((await app.request('/v1/precios', bearer(a.llave))).status).toBe(429);
    expect((await app.request('/v1/precios', bearer(b.llave))).status).toBe(200);
    expect((await app.request('/v1/precios')).status).toBe(200);
  });

  it('answers 429 past the daily quota until the next UTC midnight', async () => {
    const llaves = llavesFalsas();
    const { llave, id } = llaves.emitir({ cuotaDiaria: 2 });
    const reloj = { ahora: new Date('2026-11-30T23:00:00Z') };
    const app = armar(llaves, reloj);
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('3600');
    expect(llaves.usos).toHaveLength(2);
    reloj.ahora = new Date('2026-12-01T00:00:00Z');
    expect((await app.request('/v1/precios', bearer(llave))).status).toBe(200);
    expect(llaves.dias.get(`${id}:2026-12-01`)).toBe(1);
  });

  it('answers 503 llaves_unavailable when a key is sent and the key store fails', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar(
      {
        ...llaves,
        buscar: async () => {
          throw new Error('down');
        },
      },
      { ahora: new Date('2026-11-30T12:00:00Z') },
    );
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'llaves_unavailable' });
  });

  it('answers 503 when the daily count fails', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar(
      {
        ...llaves,
        contarDia: async () => {
          throw new Error('down');
        },
      },
      { ahora: new Date('2026-11-30T12:00:00Z') },
    );
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'llaves_unavailable' });
  });

  it('still answers when recording usage fails', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar(
      {
        ...llaves,
        registrarUso: async () => {
          throw new Error('down');
        },
      },
      { ahora: new Date('2026-11-30T12:00:00Z') },
    );
    const res = await app.request('/v1/precios', bearer(llave));
    expect(res.status).toBe(200);
  });

  it('leaves /healthz and the portal outside the key check', async () => {
    const llaves = llavesFalsas();
    const app = armar(llaves, { ahora: new Date('2026-11-30T12:00:00Z') });
    const salud = await app.request('/healthz', { headers: { Authorization: 'Bearer x' } });
    expect(salud.status).toBe(200);
    const portal = await app.request('/desarrolladores', {
      headers: { Authorization: 'Bearer x' },
    });
    expect(portal.status).toBe(200);
    expect(llaves.llamadas).toBe(0);
  });
});

describe('anonymous limit on /v1', () => {
  const MINUTO = Date.parse('2026-11-30T12:00:00Z');
  const desde = (ip: string) => ({ headers: { 'CF-Connecting-IP': ip } });

  it('answers 429 limite_excedido with Retry-After after 30 keyless calls from one IP', async () => {
    const llaves = llavesFalsas();
    const reloj = { ahora: new Date(MINUTO + 15_000) };
    const app = armar(llaves, reloj);
    for (let i = 0; i < 30; i++) {
      expect((await app.request('/v1/precios', desde('203.0.113.9'))).status).toBe(200);
    }
    const res = await app.request('/v1/precios', desde('203.0.113.9'));
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('45');
    expect(llaves.llamadas).toBe(0);
    expect(llaves.usos).toEqual([]);
  });

  it('counts each IP on its own and starts again the next minute', async () => {
    const reloj = { ahora: new Date(MINUTO) };
    const app = armar(undefined, reloj, { anonimosPorMinuto: 2 });
    await app.request('/v1/precios', desde('203.0.113.1'));
    await app.request('/v1/precios', desde('203.0.113.1'));
    expect((await app.request('/v1/precios', desde('203.0.113.1'))).status).toBe(429);
    expect((await app.request('/v1/precios', desde('203.0.113.2'))).status).toBe(200);
    reloj.ahora = new Date(MINUTO + 60_000);
    expect((await app.request('/v1/precios', desde('203.0.113.1'))).status).toBe(200);
  });

  it('shares one bucket when the request carries no CF-Connecting-IP', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) }, { anonimosPorMinuto: 1 });
    expect((await app.request('/v1/precios')).status).toBe(200);
    expect((await app.request('/v1/precios')).status).toBe(429);
  });

  it('limits every /v1 route, including unknown paths, and leaves /healthz and the portal alone', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) }, { anonimosPorMinuto: 1 });
    expect((await app.request('/v1/nada', desde('203.0.113.3'))).status).toBe(404);
    expect((await app.request('/v1/precios', desde('203.0.113.3'))).status).toBe(429);
    expect((await app.request('/healthz', desde('203.0.113.3'))).status).toBe(200);
    expect((await app.request('/desarrolladores', desde('203.0.113.3'))).status).toBe(200);
  });

  it('leaves key holders on their own limits, whatever the anonymous limit is', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: 60 });
    const app = armar(llaves, { ahora: new Date(MINUTO) }, { anonimosPorMinuto: 1 });
    for (let i = 0; i < 40; i++) {
      const res = await app.request('/v1/precios', {
        headers: { Authorization: `Bearer ${llave}`, 'CF-Connecting-IP': '203.0.113.4' },
      });
      expect(res.status).toBe(200);
    }
    expect((await app.request('/v1/precios', desde('203.0.113.4'))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('203.0.113.4'))).status).toBe(429);
  });

  it('still refuses a bad key with 401 and never spends the anonymous allowance on it', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) }, { anonimosPorMinuto: 1 });
    const mala = { headers: { Authorization: 'Bearer x', 'CF-Connecting-IP': '203.0.113.5' } };
    expect((await app.request('/v1/precios', mala)).status).toBe(401);
    expect((await app.request('/v1/precios', desde('203.0.113.5'))).status).toBe(200);
  });
});

describe('internal token', () => {
  const MINUTO = Date.parse('2026-11-30T12:00:00Z');
  const TOKEN = 'interno-'.padEnd(40, 'x');
  const con = (token: string, ip = '203.0.113.50') => ({
    headers: { Authorization: `Bearer ${token}`, 'CF-Connecting-IP': ip },
  });

  it('skips the anonymous limit and the key limits, and records no usage', async () => {
    const llaves = llavesFalsas();
    const app = armar(
      llaves,
      { ahora: new Date(MINUTO) },
      { tokenInterno: TOKEN, anonimosPorMinuto: 1 },
    );
    for (let i = 0; i < 100; i++) {
      const res = await app.request('/v1/precios', con(TOKEN));
      expect(res.status).toBe(200);
    }
    expect(llaves.llamadas).toBe(0);
    expect(llaves.usos).toEqual([]);
    expect(
      (await app.request('/v1/precios', { headers: { 'CF-Connecting-IP': '203.0.113.50' } }))
        .status,
    ).toBe(200);
    expect(
      (await app.request('/v1/precios', { headers: { 'CF-Connecting-IP': '203.0.113.50' } }))
        .status,
    ).toBe(429);
  });

  it('answers 401 to a wrong, a shorter or a longer token', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) }, { tokenInterno: TOKEN });
    for (const malo of [`${TOKEN.slice(0, -1)}y`, TOKEN.slice(0, 31), `${TOKEN}x`, 'short']) {
      const res = await app.request('/v1/precios', con(malo));
      expect(res.status).toBe(401);
      expect(await res.json()).toEqual({ error: 'api_key_invalida' });
      expect(res.headers.get('WWW-Authenticate')).toBe('Bearer');
    }
  });

  it('is off when no token is set: the same bearer is a bad key', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) });
    expect((await app.request('/v1/precios', con(TOKEN))).status).toBe(401);
  });

  it('does not open the door to a key in the URL', async () => {
    const app = armar(undefined, { ahora: new Date(MINUTO) }, { tokenInterno: TOKEN });
    expect((await app.request('/v1/precios?api_key=x', con(TOKEN))).status).toBe(401);
  });

  it('refuses a configured token under 32 characters and treats empty as unset', () => {
    expect(leerTokenInterno({})).toBeUndefined();
    expect(leerTokenInterno({ MIRADOR_INTERNAL_TOKEN: '' })).toBeUndefined();
    expect(leerTokenInterno({ MIRADOR_INTERNAL_TOKEN: TOKEN })).toBe(TOKEN);
    expect(() => leerTokenInterno({ MIRADOR_INTERNAL_TOKEN: 'corto' })).toThrow(
      'MIRADOR_INTERNAL_TOKEN must be at least 32 characters',
    );
  });
});

describe('limiteAnonimo', () => {
  const T = Date.parse('2026-11-30T12:00:00Z');

  it('returns 0 while under the limit and the wait in ms once over it', () => {
    const limite = limiteAnonimo(2);
    expect(limite('a', T + 10_000)).toBe(0);
    expect(limite('a', T + 20_000)).toBe(0);
    expect(limite('a', T + 30_000)).toBe(30_000);
    expect(limite('a', T + 60_000)).toBe(0);
  });

  it('serves a new IP once the table is full by dropping the least recently seen one', () => {
    const limite = limiteAnonimo(2, 2);
    expect(limite('a', T)).toBe(0);
    expect(limite('b', T)).toBe(0);
    expect(limite('a', T + 500)).toBe(0);
    expect(limite('c', T + 1_000)).toBe(0);
    expect(limite('a', T + 2_000)).toBe(58_000);
    expect(limite('b', T + 3_000)).toBe(0);
    expect(limite('c', T + 60_000)).toBe(0);
  });
});

describe('secure headers on /desarrolladores', () => {
  it('sends a CSP that blocks everything but inline styles, and frame protection', async () => {
    const app = armar(undefined, { ahora: new Date('2026-11-30T12:00:00Z') });
    const res = await app.request('/desarrolladores');
    expect(res.headers.get('Content-Security-Policy')).toBe(
      "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'",
    );
    expect(res.headers.get('X-Content-Type-Options')).toBe('nosniff');
    expect(res.headers.get('X-Frame-Options')).toBe('SAMEORIGIN');
  });

  it('leaves the JSON routes without a CSP', async () => {
    const app = armar(undefined, { ahora: new Date('2026-11-30T12:00:00Z') });
    expect((await app.request('/v1/precios')).headers.get('Content-Security-Policy')).toBeNull();
    expect((await app.request('/healthz')).headers.get('Content-Security-Policy')).toBeNull();
  });

  it('tells developers about the keyless limit', async () => {
    const app = armar(undefined, { ahora: new Date('2026-11-30T12:00:00Z') });
    const html = await (await app.request('/desarrolladores')).text();
    expect(html).toContain('Sin llave');
    expect(html).toContain('30 peticiones por minuto');
    expect(html).toContain('hasta 60 paraderos distintos por minuto');
    expect(html).toContain('600 peticiones por minuto');
  });
});

describe('GET /desarrolladores', () => {
  it('explains the API in Spanish, with the key header, limits, errors, terms and stored data', async () => {
    const app = armar(
      undefined,
      { ahora: new Date('2026-11-30T12:00:00Z') },
      {
        contactoDesarrolladores: 'datos@ejemplo.co',
      },
    );
    const res = await app.request('/desarrolladores');
    expect(res.status).toBe(200);
    expect(res.headers.get('Content-Type')).toMatch(/^text\/html; charset=utf-8/i);
    const html = await res.text();
    expect(html).toMatch(/^<!doctype html>/i);
    expect(html).toContain('<html lang="es">');
    expect(html).toContain('<meta name="viewport" content="width=device-width, initial-scale=1">');
    expect(html).toMatch(/<title>[^<]+<\/title>/);
    expect(html.match(/<h1[ >]/g)).toHaveLength(1);
    expect(html).toContain('<main');
    expect(html).toContain('Authorization: Bearer mir_live_');
    expect(html).toContain('<pre tabindex="0"');
    expect(html).toContain('api_key_invalida');
    expect(html).toContain('limite_excedido');
    expect(html).toContain('Retry-After');
    expect(html).toContain('Términos de uso');
    expect(html).toContain('correo de contacto');
    expect(html).toContain('nombre del proyecto');
    expect(html).toContain('href="mailto:datos@ejemplo.co');
    expect(html).not.toMatch(/<form|<input|<script/i);
  });

  it('escapes the contact address', async () => {
    const app = armar(
      undefined,
      { ahora: new Date('2026-11-30T12:00:00Z') },
      {
        contactoDesarrolladores: '"><script>x</script>@a.co',
      },
    );
    const html = await (await app.request('/desarrolladores')).text();
    expect(html).not.toContain('<script>');
    expect(html).toContain('&lt;script&gt;');
  });

  it('says how to ask for a key when no contact address is set', async () => {
    const app = armar(undefined, { ahora: new Date('2026-11-30T12:00:00Z') });
    const html = await (await app.request('/desarrolladores')).text();
    expect(html).not.toContain('mailto:');
    expect(html).toContain('Todavía no hay un correo para pedir llaves');
  });
});
