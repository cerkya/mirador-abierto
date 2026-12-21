import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { limiteAnonimo } from '../llaves/anonimos.js';
import { conActivas, sinActivas } from './activas-fakes.js';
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

const MINUTO = Date.parse('2026-12-21T13:00:00Z');
const DESCONOCIDA = `mir_live_${'A'.repeat(43)}`;

function armar(extra: Partial<AppDeps> = {}) {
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
    now: () => new Date(MINUTO + 15_000),
    ...extra,
  });
}

const desde = (ip: string, headers: Record<string, string> = {}) => ({
  headers: { 'CF-Connecting-IP': ip, ...headers },
});
const socket = (remoteAddress: string) => ({ incoming: { socket: { remoteAddress } } });

describe('keyless keying by network', () => {
  it('counts an IPv6 /64 as one client and keeps IPv4 per address', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    expect((await app.request('/v1/precios', desde('2001:db8:1:2::1'))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('2001:DB8:1:2:ffff::9'))).status).toBe(429);
    expect((await app.request('/v1/precios', desde('2001:db8:1:3::1'))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('198.51.100.1'))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('198.51.100.2'))).status).toBe(200);
  });

  it('counts an IPv4-mapped IPv6 address as the IPv4 address', () => {
    const limite = limiteAnonimo(1);
    expect(limite('198.51.100.7', MINUTO)).toBe(0);
    expect(limite('::ffff:198.51.100.7', MINUTO)).toBe(60_000);
    expect(limite('::FFFF:c633:6407', MINUTO)).toBe(60_000);
    expect(limite('::ffff:198.51.100.8', MINUTO)).toBe(0);
  });

  it('expands :: before taking the /64', () => {
    const limite = limiteAnonimo(1);
    expect(limite('2001:db8::1', MINUTO)).toBe(0);
    expect(limite('2001:db8:0:0:1::2', MINUTO)).toBe(60_000);
    expect(limite('2001:db8:0:1::1', MINUTO)).toBe(0);
  });

  it('evicts the least recently seen client when the table is full', () => {
    const limite = limiteAnonimo(2, 2);
    expect(limite('198.51.100.1', MINUTO)).toBe(0);
    expect(limite('198.51.100.2', MINUTO)).toBe(0);
    expect(limite('198.51.100.1', MINUTO)).toBe(0);
    expect(limite('198.51.100.3', MINUTO)).toBe(0);
    expect(limite('198.51.100.1', MINUTO)).toBe(60_000);
    expect(limite('198.51.100.2', MINUTO)).toBe(0);
  });

  it('keeps a refused client recent so it is not evicted into a fresh budget', () => {
    const limite = limiteAnonimo(1, 2);
    expect(limite('198.51.100.1', MINUTO)).toBe(0);
    expect(limite('198.51.100.2', MINUTO)).toBe(0);
    expect(limite('198.51.100.1', MINUTO)).toBe(60_000);
    expect(limite('198.51.100.3', MINUTO)).toBe(0);
    expect(limite('198.51.100.1', MINUTO)).toBe(60_000);
  });
});

describe('CF-Connecting-IP validation', () => {
  it('never keys on a 7,999-character header', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    expect((await app.request('/v1/precios', desde('a'.repeat(7_999)))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('b'.repeat(7_999)))).status).toBe(429);
  });

  it('falls back to one shared bucket for invalid values when there is no socket', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    expect((await app.request('/v1/precios', desde('not-an-ip'))).status).toBe(200);
    expect((await app.request('/v1/precios', desde('999.1.1.1'))).status).toBe(429);
    expect((await app.request('/v1/precios')).status).toBe(429);
  });

  it('falls back to the socket address for an invalid or missing header', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    const pedir = (headers: Record<string, string>, ip: string) =>
      app.request('/v1/precios', { headers }, socket(ip));
    expect((await pedir({ 'CF-Connecting-IP': 'x'.repeat(46) }, '203.0.113.9')).status).toBe(200);
    expect((await pedir({ 'CF-Connecting-IP': 'nope' }, '203.0.113.9')).status).toBe(429);
    expect((await pedir({}, '203.0.113.10')).status).toBe(200);
    expect((await pedir({}, '::ffff:203.0.113.10')).status).toBe(429);
  });

  it('uses a valid IPv4 or IPv6 header over the socket address', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    const pedir = (ip: string) => app.request('/v1/precios', desde(ip), socket('10.0.0.2'));
    expect((await pedir('198.51.100.20')).status).toBe(200);
    expect((await pedir('198.51.100.21')).status).toBe(200);
    expect((await pedir('2001:db8:5::1')).status).toBe(200);
    expect((await pedir('2001:db8:6::1')).status).toBe(200);
    expect((await pedir('198.51.100.20')).status).toBe(429);
  });
});

describe('unknown keys', () => {
  it('stops looking up unknown keys from one address after 10 failures a minute', async () => {
    const llaves = llavesFalsas();
    const app = armar({ llaves });
    const pedir = () =>
      app.request('/v1/precios', desde('203.0.113.50', { Authorization: `Bearer ${DESCONOCIDA}` }));
    for (let i = 0; i < 10; i++) expect((await pedir()).status).toBe(401);
    const res = await pedir();
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('45');
    expect(llaves.llamadas).toBe(10);
  });

  it('starts at most 10 lookups for a concurrent burst of unknown keys from one address', async () => {
    const llaves = llavesFalsas();
    const app = armar({ llaves });
    const pedir = () =>
      app.request('/v1/precios', desde('203.0.113.51', { Authorization: `Bearer ${DESCONOCIDA}` }));
    const rafaga = await Promise.all(Array.from({ length: 30 }, pedir));
    expect(rafaga.filter((r) => r.status === 401)).toHaveLength(10);
    expect(rafaga.filter((r) => r.status === 429)).toHaveLength(20);
    expect(llaves.llamadas).toBe(10);
    expect((await pedir()).status).toBe(429);
    expect(llaves.llamadas).toBe(10);
  });

  it('serves 20 concurrent requests with a valid key from one address, the ones past 10 after a short wait', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: 60 });
    const app = armar({ llaves });
    const respuestas = await Promise.all(
      Array.from({ length: 20 }, () =>
        app.request('/v1/precios', desde('203.0.113.56', { Authorization: `Bearer ${llave}` })),
      ),
    );
    expect(new Set(respuestas.map((r) => r.status))).toEqual(new Set([200]));
  });

  it('counts a revoked key as a failure', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ revocada: true });
    const app = armar({ llaves });
    const pedir = () =>
      app.request('/v1/precios', desde('203.0.113.52', { Authorization: `Bearer ${llave}` }));
    for (let i = 0; i < 10; i++) expect((await pedir()).status).toBe(401);
    expect((await pedir()).status).toBe(429);
  });

  it('never spends the failure budget on a valid key, and other addresses keep theirs', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: 60 });
    const app = armar({ llaves });
    const ip = '203.0.113.53';
    for (let i = 0; i < 20; i++) {
      const res = await app.request('/v1/precios', desde(ip, { Authorization: `Bearer ${llave}` }));
      expect(res.status).toBe(200);
    }
    for (let i = 0; i < 10; i++) {
      const res = await app.request(
        '/v1/precios',
        desde(ip, { Authorization: `Bearer ${DESCONOCIDA}` }),
      );
      expect(res.status).toBe(401);
    }
    const otra = await app.request(
      '/v1/precios',
      desde('203.0.113.54', { Authorization: `Bearer ${llave}` }),
    );
    expect(otra.status).toBe(200);
  });

  it('does not count a malformed key, which never reaches the lookup', async () => {
    const llaves = llavesFalsas();
    const app = armar({ llaves });
    for (let i = 0; i < 20; i++) {
      const res = await app.request(
        '/v1/precios',
        desde('203.0.113.55', { Authorization: 'Bearer x' }),
      );
      expect(res.status).toBe(401);
    }
    expect(llaves.llamadas).toBe(0);
    const res = await app.request(
      '/v1/precios',
      desde('203.0.113.55', { Authorization: `Bearer ${DESCONOCIDA}` }),
    );
    expect(res.status).toBe(401);
    expect(llaves.llamadas).toBe(1);
  });
});

describe('POST /v1/activa keyless limit', () => {
  it('counts at most 10 keyless pings a minute per client and leaves other clients alone', async () => {
    const { deps, llamadas } = conActivas();
    const app = armar({ activas: deps });
    const ping = (ip: string) => app.request('/v1/activa', { method: 'POST', ...desde(ip) });
    for (let i = 0; i < 10; i++) expect((await ping('198.51.100.30')).status).toBe(204);
    const res = await ping('198.51.100.30');
    expect(res.status).toBe(429);
    expect(await res.json()).toEqual({ error: 'limite_excedido' });
    expect(res.headers.get('Retry-After')).toBe('45');
    expect((await ping('2001:db8:7:7::1')).status).toBe(204);
    expect((await ping('198.51.100.31')).status).toBe(204);
    expect(llamadas).toHaveLength(12);
  });

  it('counts an IPv6 /64 as one client', async () => {
    const app = armar();
    const ping = (i: number) =>
      app.request('/v1/activa', { method: 'POST', ...desde(`2001:db8:8:8::${i.toString(16)}`) });
    for (let i = 1; i <= 10; i++) expect((await ping(i)).status).toBe(204);
    expect((await ping(11)).status).toBe(429);
  });

  it('leaves other keyless routes on the 30 a minute bucket', async () => {
    const app = armar();
    for (let i = 0; i < 30; i++) {
      expect((await app.request('/v1/precios', desde('198.51.100.32'))).status).toBe(200);
    }
    expect((await app.request('/v1/precios', desde('198.51.100.32'))).status).toBe(429);
  });
});
