import type { Context, MiddlewareHandler } from 'hono';
import { matchedRoutes } from 'hono/route';
import { ipCliente, limiteAnonimo, limiteFallos } from './anonimos.js';
import { esTokenInterno } from './interno.js';
import {
  ESPERA_MAXIMA_LOOKUPS_EN_VUELO_MS,
  FALLOS_DE_LLAVE_POR_MINUTO_PREDETERMINADO,
  LLAMADAS_EN_VIVO_POR_MINUTO_PREDETERMINADO,
  PARADEROS_EN_VIVO_POR_MINUTO_PREDETERMINADO,
} from './limites.js';
import { formatoValido, hashLlave, mismoHash } from './llave.js';
import type { LlavesDeps } from './types.js';

const PARAMETROS_PROHIBIDOS = new Set(['api_key', 'apikey']);
const BEARER = /^Bearer (\S+)$/i;
const MINUTO = 60_000;
const DIA = 86_400_000;
const PARADERO_EN_VIVO = /^\/v1\/paraderos\/([^/]{1,64})\/(?:llegadas|novedades|buses)$/;

const invalida = (c: Context) => {
  c.header('WWW-Authenticate', 'Bearer');
  return c.json({ error: 'api_key_invalida' }, 401);
};

const excedido = (c: Context, esperaMs: number) => {
  c.header('Retry-After', String(Math.max(1, Math.ceil(esperaMs / 1000))));
  return c.json({ error: 'limite_excedido' }, 429);
};

const noDisponible = (c: Context) => c.json({ error: 'llaves_unavailable' }, 503);

function rutaContada(c: Context): string {
  const ruta = matchedRoutes(c)
    .filter((r) => r.method !== 'ALL')
    .at(-1);
  return ruta?.path ?? 'not_found';
}

function llaveEnUrl(c: Context): boolean {
  return Object.keys(c.req.queries()).some((k) => PARAMETROS_PROHIBIDOS.has(k.toLowerCase()));
}

/**
 * Checks an optional `Authorization: Bearer mir_live_…` key on every request it guards.
 * A request with no key is counted per client (`ipCliente`, IPv6 by /64; 30 a minute by default,
 * below a key's limit) and refused past it. Keyless live stop data (`/v1/paraderos/:id/llegadas`, `novedades`,
 * `buses`) is counted apart, once per distinct stop an IP asks for in the minute (60 by default)
 * and at most 600 calls, so phones sharing a carrier IP keep polling their stop while a sweep of
 * many stops, or a loop on one stop while OTP fails, is refused.
 * A request that sends a key, valid or not,
 * is never served anonymously: it is either checked and counted or refused. A client whose
 * well-formed keys turned out unknown or revoked 10 times in the minute is refused with 429
 * before the lookup for the rest of that minute.
 */
export function exigirLlaveSiLlega(
  llaves: LlavesDeps,
  now: () => Date,
  anonimosPorMinuto?: number,
  tokenInterno?: string,
  paraderosEnVivoPorMinuto = PARADEROS_EN_VIVO_POR_MINUTO_PREDETERMINADO,
): MiddlewareHandler {
  const anonimo = limiteAnonimo(anonimosPorMinuto);
  const enVivo = limiteAnonimo(paraderosEnVivoPorMinuto);
  const llamadasEnVivo = limiteAnonimo(LLAMADAS_EN_VIVO_POR_MINUTO_PREDETERMINADO);
  const fallos = limiteFallos(
    FALLOS_DE_LLAVE_POR_MINUTO_PREDETERMINADO,
    ESPERA_MAXIMA_LOOKUPS_EN_VUELO_MS,
  );
  const ventanas = new Map<number, { inicio: number; usadas: number }>();

  return async (c, next) => {
    if (llaveEnUrl(c)) return invalida(c);
    const header = c.req.header('Authorization');
    if (header === undefined) {
      const lectura = c.req.method === 'GET' || c.req.method === 'HEAD';
      const paradero = lectura ? PARADERO_EN_VIVO.exec(c.req.path)?.[1] : undefined;
      const ip = ipCliente(c);
      const ahora = now().getTime();
      const espera =
        paradero === undefined
          ? anonimo(ip, ahora)
          : llamadasEnVivo(ip, ahora) || enVivo(ip, ahora, paradero);
      return espera > 0 ? excedido(c, espera) : next();
    }

    const llave = BEARER.exec(header)?.[1];
    if (tokenInterno !== undefined && llave && esTokenInterno(llave, tokenInterno)) return next();
    if (!llave || !formatoValido(llave)) return invalida(c);
    const ip = ipCliente(c);
    const esperaFallos = await fallos.reservar(ip, () => now().getTime());
    if (esperaFallos > 0) return excedido(c, esperaFallos);
    const hash = hashLlave(llave);
    let guardada: Awaited<ReturnType<LlavesDeps['buscar']>>;
    try {
      guardada = await llaves.buscar(hash);
    } catch {
      fallos.soltar(ip, now().getTime(), false);
      return noDisponible(c);
    }
    if (!guardada || guardada.revocada || !mismoHash(guardada.hash, hash)) {
      fallos.soltar(ip, now().getTime(), true);
      return invalida(c);
    }
    fallos.soltar(ip, now().getTime(), false);

    const ahora = now().getTime();
    const inicio = ahora - (ahora % MINUTO);
    const ventana = ventanas.get(guardada.id);
    const usadas = ventana?.inicio === inicio ? ventana.usadas : 0;
    if (usadas >= guardada.porMinuto) return excedido(c, inicio + MINUTO - ahora);
    ventanas.set(guardada.id, { inicio, usadas: usadas + 1 });

    const dia = new Date(ahora).toISOString().slice(0, 10);
    let dentro: boolean;
    try {
      dentro = await llaves.contarDia(guardada.id, dia, guardada.cuotaDiaria);
    } catch {
      return noDisponible(c);
    }
    if (!dentro) return excedido(c, ahora - (ahora % DIA) + DIA - ahora);

    await next();
    await llaves.registrarUso(guardada.id, dia, rutaContada(c)).catch(() => {});
  };
}

/** Counts keyless calls to one route per client, apart from and on top of the /v1 bucket. */
export function limiteSinLlave(porMinuto: number, now: () => Date): MiddlewareHandler {
  const limite = limiteAnonimo(porMinuto);
  return async (c, next) => {
    if (c.req.header('Authorization') !== undefined) return next();
    const espera = limite(ipCliente(c), now().getTime());
    return espera > 0 ? excedido(c, espera) : next();
  };
}
