import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import { claveCliente, limiteAnonimo } from '../llaves/anonimos.js';
import { POR_MINUTO_PREDETERMINADO } from '../llaves/limites.js';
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
const TOKEN = 'interno-'.padEnd(40, 'x');
const desconocida = (i: number) => `mir_live_${String(i).padStart(43, 'A')}`;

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
const conLlave = (ip: string, llave: string) => desde(ip, { Authorization: `Bearer ${llave}` });
const proxy = { incoming: { socket: { remoteAddress: '::ffff:10.0.0.2' } } };

describe('client key (finding 4)', () => {
  it.each([
    [
      '2001:db8:1:2::/64',
      [
        '2001:db8:1:2::1',
        '2001:0DB8:0001:0002:0000:0000:0000:0001',
        '2001:db8:1:2:ffff:ffff:ffff:ffff',
        '2001:db8:1:2::1%eth0',
      ],
    ],
    [
      '1.2.3.4',
      [
        '1.2.3.4',
        '::ffff:1.2.3.4',
        '::FFFF:0102:0304',
        '0:0:0:0:0:ffff:1.2.3.4',
        '0::ffff:1.2.3.4%eth0',
      ],
    ],
    ['0:0:0:0::/64', ['::', '::1', '0:0:0:0:0:0:0:1', '::1%lo']],
    ['fe80:0:0:0::/64', ['fe80::1%eth0', 'FE80::2%1']],
    ['1:2:3:4::/64', ['1:2:3:4:5:6:7::', '1:2:3:4::5.6.7.8', '1:2:3:4:5:6:7.8.9.10']],
  ])('keys every spelling as %s', (clave, escrituras) => {
    for (const escritura of escrituras) expect(claveCliente(escritura)).toBe(clave);
  });

  it('keeps a refused client that keeps asking and evicts the one seen least recently', () => {
    const limite = limiteAnonimo(1, 3);
    const visto = (ip: string) => (limite(ip, MINUTO) === 0 ? 'ok' : 'no');
    expect([...'abcadabacaefga'].map(visto).join(' ')).toBe(
      'ok ok ok no ok no ok no ok no ok ok ok ok',
    );
  });

  it('serves a new client at once when 10,000 hold live windows and keeps counting the rest', () => {
    const limite = limiteAnonimo(1);
    for (let i = 0; i < 10_000; i++) limite(`10.0.${i >> 8}.${i & 255}`, MINUTO + 2_000);
    expect(limite('190.85.1.1', MINUTO + 2_000)).toBe(0);
    expect(limite('10.0.0.1', MINUTO + 2_000)).toBe(58_000);
  });
});

describe('CF-Connecting-IP (finding 7)', () => {
  it('sends two addresses, a port, brackets or forwarding headers to the socket bucket', async () => {
    const app = armar({ anonimosPorMinuto: 1 });
    const pedir = (headers: HeadersInit) => app.request('/v1/precios', { headers }, proxy);
    const casos: HeadersInit[] = [
      { 'CF-Connecting-IP': '198.51.100.9 198.51.100.8' },
      [
        ['CF-Connecting-IP', '198.51.100.7'],
        ['CF-Connecting-IP', '198.51.100.8'],
      ],
      { 'CF-Connecting-IP': '198.51.100.7:443' },
      { 'CF-Connecting-IP': '[2001:db8::1]' },
      { 'CF-Connecting-IP': `2001:db8::1%${'z'.repeat(40)}` },
      {
        'X-Forwarded-For': '198.51.100.7',
        'X-Real-IP': '198.51.100.7',
        'True-Client-IP': '198.51.100.7',
        Forwarded: 'for=198.51.100.7',
      },
      { 'CF-Connecting-IP': '10.0.0.2' },
    ];
    expect((await pedir({ 'CF-Connecting-IP': '198.51.100.7, 198.51.100.8' })).status).toBe(200);
    for (const headers of casos) expect((await pedir(headers)).status).toBe(429);
    expect((await pedir({ 'CF-Connecting-IP': '198.51.100.7' })).status).toBe(200);
  });
});

describe('unknown keys (finding 6)', () => {
  it('gates one client only, shows no difference between a valid and an unknown key while gated, and leaves keyless and internal calls alone', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar({ llaves, tokenInterno: TOKEN });
    const pedir = (ip: string, l: string) => app.request('/v1/precios', conLlave(ip, l));
    const ver = async (res: Response) => [res.status, await res.text(), [...res.headers]];
    for (let i = 0; i < 10; i++)
      expect((await pedir('203.0.113.60', desconocida(i))).status).toBe(401);
    const antes = llaves.llamadas;

    const valida = await ver(await pedir('::ffff:203.0.113.60', llave));
    expect(valida).toEqual(await ver(await pedir('203.0.113.60', desconocida(99))));
    expect(valida[0]).toBe(429);
    expect(llaves.llamadas).toBe(antes);
    expect(llaves.usos).toEqual([]);

    expect((await pedir('203.0.113.60', TOKEN)).status).toBe(200);
    expect((await app.request('/v1/precios', desde('203.0.113.60'))).status).toBe(200);
    const enVivo = await app.request('/v1/paraderos/zonal-P001/llegadas', desde('203.0.113.60'));
    expect(enVivo.status).not.toBe(429);
    expect((await pedir('203.0.113.61', llave)).status).toBe(200);
    expect((await pedir('2001:db8::1', llave)).status).toBe(200);
  });

  it('bounds the lookups a simultaneous burst of distinct unknown keys starts, without refusing a valid key inside its limit', async () => {
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir({ porMinuto: POR_MINUTO_PREDETERMINADO });
    const buscar = llaves.buscar;
    const cola: (() => void)[] = [];
    let diferir = true;
    let iniciadas = 0;
    llaves.buscar = (hash) => {
      iniciadas += 1;
      if (!diferir) return buscar(hash);
      return new Promise((ok, mal) => cola.push(() => buscar(hash).then(ok, mal)));
    };
    const app = armar({ llaves });
    const rafaga = (ip: string, llaveDe: (i: number) => string, n: number) =>
      Array.from({ length: n }, (_, i) => app.request('/v1/precios', conLlave(ip, llaveDe(i))));

    const validas = rafaga('203.0.113.64', () => llave, 20);
    const desconocidas = rafaga('203.0.113.62', desconocida, 500);
    await new Promise((listo) => setTimeout(listo, 20));
    diferir = false;
    for (const soltar of cola.splice(0)) soltar();

    expect((await Promise.all(validas)).map((r) => r.status)).toEqual(Array(20).fill(200));
    const estados = (await Promise.all(desconocidas)).map((r) => r.status);
    expect(estados.every((s) => s === 401 || s === 429)).toBe(true);
    expect(iniciadas).toBeLessThanOrEqual(20 + POR_MINUTO_PREDETERMINADO);
  });

  it('keeps the gate closed when a lookup started in the previous minute fails late', async () => {
    const llaves = llavesFalsas();
    const buscar = llaves.buscar;
    let soltar = () => {};
    let diferir = true;
    llaves.buscar = (hash) => {
      if (!diferir) return buscar(hash);
      return new Promise((ok, mal) => {
        soltar = () => buscar(hash).then(ok, mal);
      });
    };
    const reloj = { t: MINUTO + 59_900 };
    const app = armar({ llaves, now: () => new Date(reloj.t) });
    const pedir = (i: number) =>
      app.request('/v1/precios', conLlave('203.0.113.63', desconocida(i)));

    const tardia = pedir(0);
    await new Promise((listo) => setTimeout(listo, 5));
    diferir = false;
    reloj.t = MINUTO + 60_100;
    for (let i = 1; i <= 10; i++) await pedir(i);
    expect((await pedir(11)).status).toBe(429);
    soltar();
    await tardia;
    const antes = llaves.llamadas;
    expect((await pedir(12)).status).toBe(429);
    expect(llaves.llamadas).toBe(antes);
  });
});

describe('POST /v1/activa (finding 15)', () => {
  it('counts every spelling of the path in one bucket and never counts a refused ping', async () => {
    const { deps, llamadas } = conActivas();
    const llaves = llavesFalsas();
    const { llave } = llaves.emitir();
    const app = armar({ activas: deps, llaves });
    const ping = (ruta: string, headers: Record<string, string> = {}) =>
      app.request(ruta, { method: 'POST', ...desde('198.51.100.33', headers) });
    for (let i = 0; i < 10; i++) expect((await ping('/v1/activa')).status).toBe(204);
    for (const ruta of ['/v1/activ%61', '/v1/%61ctiva', '/v1/activa?x=1', '/v1/x/../activa'])
      expect((await ping(ruta)).status).toBe(429);
    expect((await ping('/v1/activa', { Authorization: '' })).status).toBe(401);
    expect(llamadas).toHaveLength(10);
    expect((await ping('/v1/activa', { Authorization: `Bearer ${llave}` })).status).toBe(204);
    expect(llamadas).toHaveLength(11);
  });
});
