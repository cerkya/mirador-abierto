import type { ConjuntoPicoYPlaca } from '../pico-y-placa/ciudades.js';

const FUENTE_PRUEBA = {
  nombre: 'Decreto de prueba 1 de 2026, artículos 1 y 2',
  url: 'https://example.com/decreto-de-prueba-1-de-2026.pdf',
} as const;

export const CIUDAD_DE_PRUEBA: ConjuntoPicoYPlaca = {
  ciudad: 'Ciudad de prueba',
  revisado: '2026-12-09',
  reglas: [
    {
      vehiculo: 'particular',
      vigenteDesde: '2026-07-01',
      vigenteHasta: '2026-12-31',
      fuente: FUENTE_PRUEBA,
      horario: {
        dias: [1, 2, 3, 4, 5],
        franjas: [
          { desde: '07:00', hasta: '08:30' },
          { desde: '11:30', hasta: '14:30' },
          { desde: '17:30', hasta: '19:30' },
        ],
      },
      esquema: {
        tipo: 'dia-fijo',
        festivos: 'sin-medida',
        digito: 'ultimo',
        porDia: { 1: [1, 2], 2: [3, 4], 3: [5, 6], 4: [7, 8], 5: [9, 0] },
      },
    },
    {
      vehiculo: 'moto',
      vigenteDesde: '2026-07-01',
      vigenteHasta: '2026-12-31',
      fuente: FUENTE_PRUEBA,
      horario: { dias: [1, 2, 3, 4, 5, 6], desde: '05:00', hasta: '20:00' },
      esquema: {
        tipo: 'dia-fijo',
        festivos: 'sin-medida',
        digito: 'primero',
        porDia: { 1: [0, 1], 2: [2, 3], 3: [4, 5], 4: [6, 7], 5: [8, 9] },
      },
    },
  ],
  municipio: '00001',
  municipios: ['00001', '00002'],
};
