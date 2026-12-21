import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

export const PREFIJO_LLAVE = 'mir_live_';
const FORMATO = /^mir_live_[A-Za-z0-9_-]{43}$/;

export function hashLlave(llave: string): Buffer {
  return createHash('sha256').update(llave).digest();
}

export function generarLlave() {
  const llave = `${PREFIJO_LLAVE}${randomBytes(32).toString('base64url')}`;
  return { llave, prefijo: llave.slice(0, 15), hash: hashLlave(llave) };
}

export function formatoValido(llave: string): boolean {
  return FORMATO.test(llave);
}

export function mismoHash(a: Buffer, b: Buffer): boolean {
  return a.length === b.length && timingSafeEqual(a, b);
}
