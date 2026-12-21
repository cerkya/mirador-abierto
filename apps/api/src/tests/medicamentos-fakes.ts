import type { FilaRegistro, MedicamentosDeps } from '../medicamentos/types.js';

export const sinMedicamentos: MedicamentosDeps = {
  version: async () => null,
  filas: async () => [],
};

export const IMPORTADO = new Date('2026-11-29T05:00:00Z');

export function fila(parcial: Partial<FilaRegistro> = {}): FilaRegistro {
  return {
    registro: 'INVIMA 2015M-004879-R3',
    producto: 'RYTMONORM® 300 MG TABLETAS',
    titular: 'LABORATORIOS FRANCO COLOMBIANO LAFRANCOL S.A.S',
    estadoregistro: 'Vigente',
    vencimientos: [],
    principios: ['PROPAFENONA CLORHIDRATO'],
    forma: 'TABLETA CUBIERTA (GRAGEA)',
    via: 'ORAL',
    presentaciones: ['CAJA POR 10 TABLETAS EN BLISTER.'],
    ...parcial,
  };
}

export function conFilas(
  filas: FilaRegistro[],
  version: Date | null = IMPORTADO,
): MedicamentosDeps {
  return { version: async () => version, filas: async () => filas };
}
