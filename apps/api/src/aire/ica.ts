import type { CategoriaIca } from './types.js';

type Tramo = {
  desde: number;
  hasta: number;
  icaDesde: number;
  icaHasta: number;
  categoria: CategoriaIca;
};

const TRAMOS_PM25: readonly Tramo[] = [
  { desde: 0, hasta: 12, icaDesde: 0, icaHasta: 50, categoria: 'buena' },
  { desde: 13, hasta: 37, icaDesde: 51, icaHasta: 100, categoria: 'aceptable' },
  { desde: 38, hasta: 55, icaDesde: 101, icaHasta: 150, categoria: 'danina-grupos-sensibles' },
  { desde: 56, hasta: 150, icaDesde: 151, icaHasta: 200, categoria: 'danina' },
  { desde: 151, hasta: 250, icaDesde: 201, icaHasta: 300, categoria: 'muy-danina' },
  { desde: 251, hasta: 500, icaDesde: 301, icaHasta: 500, categoria: 'peligrosa' },
];

/**
 * The Colombian air quality index for a PM2.5 concentration in µg/m³, with the
 * breakpoints of Resolución 2254 de 2017. The concentration is rounded to a whole
 * number first, as the table has whole-number bands; anything above 500 reads 500.
 */
export function icaPm25(concentracion: number): { ica: number; categoria: CategoriaIca } {
  const c = Math.min(Math.round(concentracion), 500);
  const t = TRAMOS_PM25.find((x) => c <= x.hasta) ?? TRAMOS_PM25[TRAMOS_PM25.length - 1];
  const ica = ((t.icaHasta - t.icaDesde) / (t.hasta - t.desde)) * (c - t.desde) + t.icaDesde;
  return { ica: Math.round(ica), categoria: t.categoria };
}
