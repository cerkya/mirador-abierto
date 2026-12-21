const COMBINING = /\p{M}/gu;
const SUFIJO = /(?: (?:S ?A ?S|S ?A|LTDA))+$/;

export function sinAcentos(texto: string): string {
  return texto.normalize('NFD').replace(COMBINING, '').toUpperCase();
}

export function normalizarNombre(nombre: string): string {
  const base = sinAcentos(nombre).replace(/[.,;]/g, '').replace(/\s+/g, ' ').trim();
  return base.replace(SUFIJO, '').trim();
}
