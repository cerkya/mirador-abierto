import { Hono } from 'hono';
import { describe, expect, it } from 'vitest';
import { claveCliente, limitePorIp } from '../rate-limit.js';

const T = Date.parse('2026-12-21T13:00:00Z');
const proxy = { incoming: { socket: { remoteAddress: '::ffff:10.0.0.2' } } };

function app(limite: number, maxClientes: number) {
  const a = new Hono();
  a.post(
    '/',
    limitePorIp(limite, () => new Date(T), maxClientes),
    (c) => c.text('ok'),
  );
  return a;
}

describe('limitePorIp client key and table', () => {
  it.each([
    ['2001:db8:1:2::/64', ['2001:db8:1:2::1', '2001:0DB8:0001:0002::1%eth0']],
    ['1.2.3.4', ['1.2.3.4', '::ffff:1.2.3.4', '::FFFF:0102:0304', '0:0:0:0:0:ffff:1.2.3.4']],
    ['0:0:0:0::/64', ['::', '::1']],
  ])('keys every spelling as %s', (clave, escrituras) => {
    for (const escritura of escrituras) expect(claveCliente(escritura)).toBe(clave);
  });

  it('keeps a refused IP that keeps asking and evicts the one seen least recently', async () => {
    const a = app(1, 3);
    const vistos: string[] = [];
    for (const n of '12314121315671') {
      const res = await a.request('/', {
        method: 'POST',
        headers: { 'CF-Connecting-IP': `198.51.100.${n}` },
      });
      vistos.push(res.status === 200 ? 'ok' : 'no');
    }
    expect(vistos.join(' ')).toBe('ok ok ok no ok no ok no ok no ok ok ok ok');
  });

  it('sends two addresses, a port or forwarding headers to the socket bucket', async () => {
    const a = app(1, 100);
    const pedir = (headers: HeadersInit) => a.request('/', { method: 'POST', headers }, proxy);
    const casos: HeadersInit[] = [
      [
        ['CF-Connecting-IP', '198.51.100.7'],
        ['CF-Connecting-IP', '198.51.100.8'],
      ],
      { 'CF-Connecting-IP': '198.51.100.7:443' },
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
