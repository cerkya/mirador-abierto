import type { CiclorrutasDeps, FilaCiclorruta } from '../ciclorrutas/types.js';

export const IMPORTADO_CICLORRUTAS = new Date('2026-12-14T07:00:00Z');

export function filaCiclorruta(codigo: string, coordenadas: unknown): FilaCiclorruta {
  return { codigo, coordenadas };
}

export function conCiclorrutas(
  filas: FilaCiclorruta[],
  version: Date | null = IMPORTADO_CICLORRUTAS,
): CiclorrutasDeps {
  return { version: async () => version, filas: async () => filas };
}
