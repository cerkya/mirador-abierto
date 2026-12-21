const PESOS = new Intl.NumberFormat('es-CO', {
  style: 'currency',
  currency: 'COP',
  maximumFractionDigits: 0,
});
const NUMERO = new Intl.NumberFormat('es-CO');
const FECHA = new Intl.DateTimeFormat('es-CO', { dateStyle: 'long', timeZone: 'UTC' });
const DIA = /^\d{4}-\d{2}-\d{2}$/;

export const pesos = (valor: number) => PESOS.format(valor);

export const numero = (valor: number) => NUMERO.format(valor);

/** A calendar day `YYYY-MM-DD`, or null when it is not a real day. */
export function diaValido(valor: string): string | null {
  if (!DIA.test(valor)) return null;
  const fecha = new Date(`${valor}T00:00:00Z`);
  return !Number.isNaN(fecha.getTime()) && fecha.toISOString().startsWith(valor) ? valor : null;
}

export function fechaLarga(dia: string): string {
  return FECHA.format(new Date(`${dia}T00:00:00Z`));
}
