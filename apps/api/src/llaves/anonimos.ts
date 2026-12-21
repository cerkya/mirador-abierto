import { isIP } from 'node:net';
import { getConnInfo } from '@hono/node-server/conninfo';
import type { Context } from 'hono';
import { ANONIMOS_POR_MINUTO_PREDETERMINADO } from './limites.js';

const MINUTO = 60_000;
const LARGO_MAXIMO_IP = 45;
export const MAX_CLIENTES = 10_000;
export const IP_DESCONOCIDA = 'desconocida';

type Ventana = { inicio: number; usadas: number; items?: Set<string> };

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
 * The client address: `CF-Connecting-IP` when it is a valid IPv4 or IPv6 address of at most 45
 * characters, else the socket's remote address, else one shared key for every such request.
 */
export function ipCliente(c: Context): string {
  const cabecera = c.req.header('CF-Connecting-IP')?.trim();
  if (esIp(cabecera)) return cabecera;
  const socket = direccionDelSocket(c);
  return esIp(socket) ? socket : IP_DESCONOCIDA;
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
 * IPv4 address, any other IPv6 address as its /64, and anything else unchanged.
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

function tablaDeVentanas(maxClientes: number) {
  const ventanas = new Map<string, Ventana>();
  const tomar = (ip: string, inicio: number): Ventana => {
    const clave = claveCliente(ip);
    const actual = ventanas.get(clave);
    ventanas.delete(clave);
    if (!actual && ventanas.size >= maxClientes) {
      const masAntigua = ventanas.keys().next().value;
      if (masAntigua !== undefined) ventanas.delete(masAntigua);
    }
    const ventana =
      actual !== undefined && actual.inicio >= inicio ? actual : { inicio, usadas: 0 };
    ventanas.set(clave, ventana);
    return ventana;
  };
  const buscar = (ip: string): Ventana | undefined => ventanas.get(claveCliente(ip));
  return { tomar, buscar };
}

/**
 * Fixed one-minute window per client (see `claveCliente`), kept in memory. Answers 0 when the call
 * may go ahead, or the milliseconds until the window ends. With an `item`, the client is charged
 * once per item and window: a repeat of an item already charged goes ahead even past the limit.
 * When the table holds `maxClientes` clients, a client it has not seen replaces the one seen
 * least recently.
 */
export function limiteAnonimo(
  porMinuto = ANONIMOS_POR_MINUTO_PREDETERMINADO,
  maxClientes = MAX_CLIENTES,
): (ip: string, ahora: number, item?: string) => number {
  const { tomar } = tablaDeVentanas(maxClientes);
  return (ip, ahora, item) => {
    const inicio = ahora - (ahora % MINUTO);
    const ventana = tomar(ip, inicio);
    if (item !== undefined && ventana.items?.has(item)) return 0;
    if (ventana.usadas >= porMinuto) return inicio + MINUTO - ahora;
    ventana.usadas += 1;
    if (item !== undefined) {
      ventana.items ??= new Set();
      ventana.items.add(item);
    }
    return 0;
  };
}

/**
 * A budget of failures per client and minute that also counts the attempts still in flight.
 * `reservar` waits while in-flight attempts fill the budget, for at most `esperaMaximaMs`, then
 * answers 0 with a slot taken, or the milliseconds to wait before trying again (the rest of the
 * window once the failures alone fill the budget, else `esperaMaximaMs`). `soltar` frees the
 * slot and, for a confirmed failure, charges it to the window of the moment it failed.
 */
export function limiteFallos(
  porMinuto: number,
  esperaMaximaMs: number,
  maxClientes = MAX_CLIENTES,
) {
  const { tomar, buscar } = tablaDeVentanas(maxClientes);
  type Vuelo = { cuenta: number; esperando: Set<() => void> };
  const enVuelo = new Map<string, Vuelo>();
  const fallosEn = (ip: string, inicio: number) => {
    const ventana = buscar(ip);
    return ventana !== undefined && ventana.inicio >= inicio ? ventana.usadas : 0;
  };
  const despertarTodos = (vuelo: Vuelo) => {
    for (const despertar of [...vuelo.esperando]) despertar();
  };
  const vueloDe = (clave: string): Vuelo => {
    const actual = enVuelo.get(clave);
    enVuelo.delete(clave);
    if (!actual && enVuelo.size >= maxClientes) {
      const [masAntigua] = enVuelo;
      if (masAntigua !== undefined) {
        enVuelo.delete(masAntigua[0]);
        despertarTodos(masAntigua[1]);
      }
    }
    const vuelo = actual ?? { cuenta: 0, esperando: new Set<() => void>() };
    enVuelo.set(clave, vuelo);
    return vuelo;
  };
  const olvidarSiLibre = (clave: string) => {
    const vuelo = enVuelo.get(clave);
    if (vuelo !== undefined && vuelo.cuenta === 0 && vuelo.esperando.size === 0) {
      enVuelo.delete(clave);
    }
  };
  return {
    async reservar(ip: string, ahora: () => number): Promise<number> {
      const clave = claveCliente(ip);
      const hasta = performance.now() + esperaMaximaMs;
      for (;;) {
        const t = ahora();
        const inicio = t - (t % MINUTO);
        const fallos = fallosEn(ip, inicio);
        if (fallos >= porMinuto) {
          olvidarSiLibre(clave);
          return inicio + MINUTO - t;
        }
        const vuelo = vueloDe(clave);
        if (fallos + vuelo.cuenta < porMinuto) {
          vuelo.cuenta += 1;
          return 0;
        }
        const resto = hasta - performance.now();
        if (resto <= 0) {
          olvidarSiLibre(clave);
          return esperaMaximaMs;
        }
        await new Promise<void>((listo) => {
          const despertar = () => {
            clearTimeout(reloj);
            vuelo.esperando.delete(despertar);
            listo();
          };
          const reloj = setTimeout(despertar, resto);
          vuelo.esperando.add(despertar);
        });
      }
    },
    clientesEnVuelo: (): number => enVuelo.size,
    soltar(ip: string, ahora: number, fallo: boolean): void {
      if (fallo) tomar(ip, ahora - (ahora % MINUTO)).usadas += 1;
      const clave = claveCliente(ip);
      const vuelo = enVuelo.get(clave);
      if (vuelo === undefined) return;
      vuelo.cuenta = Math.max(0, vuelo.cuenta - 1);
      despertarTodos(vuelo);
      olvidarSiLibre(clave);
    },
  };
}
