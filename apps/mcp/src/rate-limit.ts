import { isIP } from 'node:net';
import { getConnInfo } from '@hono/node-server/conninfo';
import type { Context, MiddlewareHandler } from 'hono';

const VENTANA_MS = 60_000;
const MAX_CLIENTES = 10_000;
const LARGO_MAXIMO_IP = 45;

const esIp = (valor: string | undefined): valor is string =>
  valor !== undefined && valor.length <= LARGO_MAXIMO_IP && isIP(valor) !== 0;

function direccionDelSocket(c: Context): string | undefined {
  try {
    return getConnInfo(c).remote.address;
  } catch {
    return undefined;
  }
}

/**
 * The client IP: `CF-Connecting-IP` when it is a valid IPv4 or IPv6 address of at most 45
 * characters, else the socket's remote address, else one shared key. `X-Forwarded-For` is never
 * read. Never logged or stored beyond a minute.
 */
export function ipCliente(c: Context): string {
  const cabecera = c.req.header('CF-Connecting-IP')?.trim();
  if (esIp(cabecera)) return cabecera;
  const socket = direccionDelSocket(c);
  return esIp(socket) ? socket : 'desconocida';
}

function grupos(parte: string): number[] {
  if (parte === '') return [];
  return parte.split(':').flatMap((g) => {
    if (!g.includes('.')) return [Number.parseInt(g, 16)];
    const [a = 0, b = 0, c = 0, d = 0] = g.split('.').map(Number);
    return [(a << 8) | b, (c << 8) | d];
  });
}

function gruposIpv6(ip: string): number[] {
  const [cabeza = '', cola] = ip.split('::');
  if (cola === undefined) return grupos(cabeza);
  const inicio = grupos(cabeza);
  const fin = grupos(cola);
  return [...inicio, ...Array<number>(8 - inicio.length - fin.length).fill(0), ...fin];
}

/**
 * The key a client is counted under: an IPv4 address as is, an IPv4-mapped IPv6 address as its
 * IPv4 address, any other IPv6 address as its /64, and anything else unchanged. Mirrors
 * `claveCliente` in apps/api/src/llaves/anonimos.ts, which this package does not depend on.
 */
export function claveCliente(ip: string): string {
  const direccion = ip.split('%')[0] ?? ip;
  if (isIP(direccion) !== 6) return ip;
  const g = gruposIpv6(direccion.toLowerCase());
  if (g.slice(0, 5).every((x) => x === 0) && g[5] === 0xffff) {
    const [alto = 0, bajo = 0] = g.slice(6);
    return `${alto >> 8}.${alto & 255}.${bajo >> 8}.${bajo & 255}`;
  }
  return `${g
    .slice(0, 4)
    .map((x) => x.toString(16))
    .join(':')}::/64`;
}

const rechazar = (c: Context) =>
  c.json(
    {
      jsonrpc: '2.0',
      error: {
        code: -32000,
        message: 'Demasiadas consultas. Espera un minuto e intenta de nuevo.',
      },
      id: null,
    },
    429,
    { 'Retry-After': '60' },
  );

/**
 * One-minute window per client (see `claveCliente`), kept in memory. When the table holds
 * `maxClientes` clients, a client it has not seen replaces the one seen least recently.
 */
export function limitePorIp(
  limite: number,
  now: () => Date,
  maxClientes = MAX_CLIENTES,
): MiddlewareHandler {
  const ventanas = new Map<string, { cuenta: number; fin: number }>();
  return async (c, next) => {
    const ahora = now().getTime();
    const clave = claveCliente(ipCliente(c));
    let v = ventanas.get(clave);
    ventanas.delete(clave);
    if (!v && ventanas.size >= maxClientes) {
      const masAntigua = ventanas.keys().next().value;
      if (masAntigua !== undefined) ventanas.delete(masAntigua);
    }
    if (!v || v.fin <= ahora) v = { cuenta: 0, fin: ahora + VENTANA_MS };
    ventanas.set(clave, v);
    v.cuenta += 1;
    if (v.cuenta > limite) return rechazar(c);
    await next();
  };
}
