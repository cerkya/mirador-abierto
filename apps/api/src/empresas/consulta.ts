import { z } from 'zod';
import { sinAcentos } from './nombre.js';
import type { BusquedaEmpresa } from './types.js';

const entrada = z.string().trim().min(1).max(100);
const SEPARADORES = /[.\s-]/g;
const SOLO_DIGITOS = /^\d+$/;
const DV_TRAS_GUION = /-\s*\d$/;
const LETRAS = /\p{L}/gu;
const NIT_DE_EMPRESA = /^[89]\d{8}$/;

export function parseConsulta(q: string | undefined): BusquedaEmpresa | null {
  const parsed = entrada.safeParse(q);
  if (!parsed.success) return null;
  const texto = parsed.data;
  const compacto = texto.replace(SEPARADORES, '');
  if (SOLO_DIGITOS.test(compacto)) {
    const nit = nitDe(compacto, DV_TRAS_GUION.test(texto));
    return nit ? { tipo: 'nit', nit } : null;
  }
  const letras = texto.match(LETRAS) ?? [];
  if (letras.length < 3) return null;
  return { tipo: 'nombre', prefijo: sinAcentos(texto).replace(/\s+/g, ' ') };
}

function nitDe(digitos: string, dvTrasGuion: boolean): string | null {
  const nit = dvTrasGuion
    ? digitos.slice(0, -1)
    : digitos.length === 10
      ? digitos.slice(0, 9)
      : digitos;
  return NIT_DE_EMPRESA.test(nit) ? nit : null;
}
