import type { Modalidad, Tasas, Trm } from './types.js';

const FECHA = /^(\d{4}-\d{2}-\d{2})(T[\d:.]+)?$/;
const NUMERO = /^\d+([.,]\d+)?$/;

type Registro = Record<string, unknown>;

function filas(cuerpo: unknown): Registro[] {
  if (!Array.isArray(cuerpo)) return [];
  return cuerpo.filter(
    (f): f is Registro => typeof f === 'object' && f !== null && !Array.isArray(f),
  );
}

function fecha(valor: unknown): string | null {
  return typeof valor === 'string' ? (FECHA.exec(valor.trim())?.[1] ?? null) : null;
}

function numero(valor: unknown, sufijo = ''): number | null {
  if (typeof valor !== 'string') return null;
  let texto = valor.trim();
  if (sufijo && texto.endsWith(sufijo)) texto = texto.slice(0, -sufijo.length).trim();
  return NUMERO.test(texto) ? Number(texto.replace(',', '.')) : null;
}

/**
 * The tasa de usura for an interés bancario corriente: 1.5 times it (Código de Comercio
 * art. 884), rounded to 2 decimals. Works in hundredths so 19.51 gives 29.27, not 29.26.
 */
export function usura(interesBancarioCorriente: number): number {
  return Math.round((Math.round(interesBancarioCorriente * 100) * 3) / 2) / 100;
}

/**
 * Reads the TRM dataset (`32sa-8pi3`): the row with the newest `vigenciadesde`, with the last
 * day it applies (a weekend or holiday TRM covers several days).
 */
export function leerTrm(cuerpo: unknown): Trm | null {
  let mejor: Trm | null = null;
  for (const f of filas(cuerpo)) {
    const valor = numero(f.valor);
    const dia = fecha(f.vigenciadesde);
    if (valor === null || valor <= 0 || !dia) continue;
    const hasta = fecha(f.vigenciahasta);
    const vigenteHasta = hasta && hasta >= dia ? hasta : dia;
    if (!mejor || dia > mejor.fecha) mejor = { valor, fecha: dia, vigenteHasta };
  }
  return mejor;
}

/**
 * Reads the interés bancario corriente dataset (`pare-7x5i`): every modalidad of the newest
 * `vigencia_desde`, with its usura, sorted by modalidad.
 */
export function leerTasas(cuerpo: unknown): Tasas | null {
  const legibles = filas(cuerpo).flatMap((f) => {
    const desde = fecha(f.vigencia_desde);
    const interes = numero(f.interes_bancario_corriente, '%');
    const modalidad =
      typeof f.modalidad === 'string' ? f.modalidad.replace(/\s+/g, ' ').trim() : '';
    return desde && interes !== null && modalidad ? [{ f, desde, interes, modalidad }] : [];
  });
  if (!legibles.length) return null;
  const desde = legibles.reduce((max, l) => (l.desde > max ? l.desde : max), legibles[0].desde);
  const vigentes = legibles.filter((l) => l.desde === desde);
  const primera = vigentes[0].f;
  const modalidades: Modalidad[] = vigentes
    .map((l) => ({
      modalidad: l.modalidad,
      interesBancarioCorriente: l.interes,
      usura: usura(l.interes),
    }))
    .sort((a, b) => (a.modalidad < b.modalidad ? -1 : a.modalidad > b.modalidad ? 1 : 0));
  return {
    resolucion: typeof primera.resolucion === 'string' ? primera.resolucion.trim() || null : null,
    vigenciaDesde: desde,
    vigenciaHasta: fecha(primera.vigencia_hasta),
    modalidades,
  };
}
