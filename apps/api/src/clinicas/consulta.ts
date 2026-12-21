import { sinAcentos } from '../empresas/nombre.js';
import { textoDe } from '../secop/limpieza.js';
import type { ConsultaClinicas } from './types.js';

export const CODIGO_SEDE = /^\d{12}$/;
const SOLO_NUMERO = /^[\d.\s-]+$/;
const NIT_EMPRESA = /^[89]\d{8}$/;
const MAX_PALABRAS = 8;

function numero(q: string): { numero: string; nit: string | null } | null {
  const digitos = q.replace(/\D/g, '');
  if (![9, 10, 12].includes(digitos.length)) return null;
  const base = digitos.length === 12 ? '' : digitos.slice(0, 9);
  return { numero: digitos, nit: NIT_EMPRESA.test(base) ? base : null };
}

export function parseConsultaClinicas(query: {
  q?: string;
  municipio?: string;
}): ConsultaClinicas | null {
  let municipio: string | null = null;
  if (query.municipio !== undefined) {
    municipio = textoDe(query.municipio, 3);
    if (!municipio) return null;
  }
  const q = query.q?.trim();
  if (!q) return null;
  if (SOLO_NUMERO.test(q)) {
    const n = numero(q);
    return n ? { tipo: 'numero', ...n, municipio } : null;
  }
  if (!textoDe(q, 3)) return null;
  const palabras = sinAcentos(q)
    .replaceAll('.', '')
    .split(/[^A-Z0-9]+/)
    .filter(Boolean)
    .slice(0, MAX_PALABRAS);
  return palabras.length > 0 ? { tipo: 'nombre', palabras, municipio } : null;
}
