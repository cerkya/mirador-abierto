const DIACRITICOS = /\p{Diacritic}/gu;

/** Uppercase without accents, for matching what people type. */
export function normalizar(texto: string): string {
  return texto.normalize('NFD').replace(DIACRITICOS, '').toUpperCase();
}

export function recortar(texto: string | null, max = 300): string | null {
  if (texto === null || texto.length <= max) return texto;
  return `${texto.slice(0, max - 1)}…`;
}
