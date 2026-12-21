import { createHash, timingSafeEqual } from 'node:crypto';

const MIN_CARACTERES = 32;

/** Reads `MIRADOR_INTERNAL_TOKEN`: unset or empty turns the feature off, a short value stops startup. */
export function leerTokenInterno(env: Record<string, string | undefined>): string | undefined {
  const token = env.MIRADOR_INTERNAL_TOKEN;
  if (!token) return undefined;
  if (token.length < MIN_CARACTERES)
    throw new Error(`MIRADOR_INTERNAL_TOKEN must be at least ${MIN_CARACTERES} characters`);
  return token;
}

const huella = (valor: string) => createHash('sha256').update(valor).digest();

export function esTokenInterno(token: string, esperado: string): boolean {
  return timingSafeEqual(huella(token), huella(esperado));
}
