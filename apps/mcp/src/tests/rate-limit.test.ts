import { Hono } from 'hono';
import { describe, expect, it } from 'vitest';
import { limitePorIp } from '../rate-limit.js';

const T = Date.parse('2026-11-30T12:00:00Z');

function app(limite: number, maxClientes: number, reloj: { t: number }) {
  return new Hono().post(
    '/',
    limitePorIp(limite, () => new Date(reloj.t), maxClientes),
    (c) => c.text('ok'),
  );
}

const desde = (ip: string) => ({ method: 'POST', headers: { 'CF-Connecting-IP': ip } });
const socket = (remoteAddress: string) => ({ incoming: { socket: { remoteAddress } } });

describe('limitePorIp table', () => {
  it('serves a new IP when every slot is taken by dropping the least recently seen one', async () => {
    const reloj = { t: T };
    const a = app(2, 2, reloj);
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(200);
    expect((await a.request('/', desde('198.51.100.2'))).status).toBe(200);
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(200);
    expect((await a.request('/', desde('198.51.100.3'))).status).toBe(200);
    const refusada = await a.request('/', desde('198.51.100.1'));
    expect(refusada.status).toBe(429);
    expect(refusada.headers.get('Retry-After')).toBe('60');
    expect(await refusada.json()).toMatchObject({
      jsonrpc: '2.0',
      error: { code: -32000 },
      id: null,
    });
    expect((await a.request('/', desde('198.51.100.2'))).status).toBe(200);
  });

  it('keeps a refused IP recent so it is not evicted into a fresh window', async () => {
    const reloj = { t: T };
    const a = app(1, 2, reloj);
    await a.request('/', desde('198.51.100.1'));
    await a.request('/', desde('198.51.100.2'));
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(429);
    expect((await a.request('/', desde('198.51.100.3'))).status).toBe(200);
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(429);
  });

  it('starts a fresh window once the minute has passed', async () => {
    const reloj = { t: T };
    const a = app(1, 2, reloj);
    await a.request('/', desde('198.51.100.1'));
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(429);
    reloj.t = T + 60_000;
    expect((await a.request('/', desde('198.51.100.1'))).status).toBe(200);
  });
});

describe('limitePorIp client keying', () => {
  it('counts an IPv6 /64 as one client and an IPv4-mapped address as its IPv4 address', async () => {
    const a = app(1, 100, { t: T });
    expect((await a.request('/', desde('2001:db8:1:2::1'))).status).toBe(200);
    expect((await a.request('/', desde('2001:DB8:1:2:ffff::9'))).status).toBe(429);
    expect((await a.request('/', desde('2001:db8:1:3::1'))).status).toBe(200);
    expect((await a.request('/', desde('198.51.100.7'))).status).toBe(200);
    expect((await a.request('/', desde('::ffff:198.51.100.7'))).status).toBe(429);
    expect((await a.request('/', desde('198.51.100.8'))).status).toBe(200);
  });

  it('never keys on a 7,999-character header', async () => {
    const a = app(1, 100, { t: T });
    expect((await a.request('/', desde('a'.repeat(7_999)))).status).toBe(200);
    expect((await a.request('/', desde('b'.repeat(7_999)))).status).toBe(429);
  });

  it('falls back to the socket address for an invalid header, else to one shared key', async () => {
    const a = app(1, 100, { t: T });
    expect((await a.request('/', desde('not-an-ip'))).status).toBe(200);
    expect((await a.request('/', desde('999.1.1.1'))).status).toBe(429);
    expect((await a.request('/', desde('nope'), socket('203.0.113.9'))).status).toBe(200);
    expect((await a.request('/', desde('x'.repeat(46)), socket('203.0.113.10'))).status).toBe(200);
    expect((await a.request('/', { method: 'POST' }, socket('::ffff:203.0.113.10'))).status).toBe(
      429,
    );
  });

  it('uses a valid IPv4 or IPv6 header over the socket address', async () => {
    const a = app(1, 100, { t: T });
    const pedir = (ip: string) => a.request('/', desde(ip), socket('10.0.0.2'));
    expect((await pedir('198.51.100.20')).status).toBe(200);
    expect((await pedir('198.51.100.21')).status).toBe(200);
    expect((await pedir('2001:db8:5::1')).status).toBe(200);
    expect((await pedir('2001:db8:6::1')).status).toBe(200);
    expect((await pedir('198.51.100.20')).status).toBe(429);
  });
});
