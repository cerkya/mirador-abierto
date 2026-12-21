import type { FilaLugar, LugaresDeps } from '../lugares/types.js';

export const sinLugares: LugaresDeps = {
  version: async () => null,
  filas: async () => [],
};

export const IMPORTADO_LUGARES = new Date('2026-12-13T08:30:00Z');

export function filaLugar(parcial: Partial<FilaLugar> = {}): FilaLugar {
  return {
    codigo: 'osm-n7661777476',
    nombre: 'Chapinero',
    tipo: 'barrio',
    latitud: 4.63658512,
    longitud: -74.06502049,
    radio: null,
    alias: [],
    ...parcial,
  };
}

export function conLugares(
  filas: FilaLugar[],
  version: Date | null = IMPORTADO_LUGARES,
): LugaresDeps {
  return { version: async () => version, filas: async () => filas };
}
