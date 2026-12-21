import type { FilaParadero, ParaderosDeps } from '../paraderos/types.js';

export const sinParaderos: ParaderosDeps = {
  version: async () => null,
  filas: async () => [],
};

export const IMPORTADO = new Date('2026-11-29T07:00:00Z');

export function fila(parcial: Partial<FilaParadero> = {}): FilaParadero {
  return {
    codigo: '005A13',
    tipo: 'zonal',
    nombre: 'Instituto Nacional de Cancerología',
    direccion: 'AC 1 - KR 9',
    latitud: 4.58880406,
    longitud: -74.08405272,
    ...parcial,
  };
}

export function conFilas(filas: FilaParadero[], version: Date | null = IMPORTADO): ParaderosDeps {
  return { version: async () => version, filas: async () => filas };
}
