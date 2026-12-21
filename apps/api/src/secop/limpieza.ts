import { sinAcentos } from '../empresas/nombre.js';

const FECHA = /^(\d{4}-\d{2}-\d{2})/;
const MONTO = /^\d+(\.\d+)?$/;
const LETRAS = /\p{L}/gu;

export function texto(valor: string | null): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  return limpio ? limpio : null;
}

export function monto(valor: string | null): number | null {
  const limpio = valor?.trim();
  if (!limpio || !MONTO.test(limpio)) return null;
  return Math.round(Number(limpio));
}

export function fecha(valor: string | null): string | null {
  return FECHA.exec(valor?.trim() ?? '')?.[1] ?? null;
}

export function enlace(valor: string | null): string | null {
  const limpio = texto(valor);
  return limpio?.startsWith('https://') ? limpio : null;
}

export function textoDe(valor: string | undefined, minLetras: number): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  if (!limpio || limpio.length > 60) return null;
  if ((limpio.match(LETRAS) ?? []).length < minLetras) return null;
  return sinAcentos(limpio);
}
