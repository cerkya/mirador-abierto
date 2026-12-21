/** A plate digit. */
export type Digito = 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9;
/** An ISO weekday: 1 Monday … 7 Sunday. */
export type DiaIso = 1 | 2 | 3 | 4 | 5 | 6 | 7;

type Hora = `${0 | 1}${Digito}` | `2${0 | 1 | 2 | 3}`;
/** A time of day as HH:MM, 00:00 to 23:59. */
export type HoraMinuto = `${Hora}:${0 | 1 | 2 | 3 | 4 | 5}${Digito}`;
/** A date as YYYY-MM-DD. */
export type Fecha = `${number}-${number}-${number}`;

/** One restricted window on the days of a horario. */
export type Horario = { dias: DiaIso[]; desde: HoraMinuto; hasta: HoraMinuto };

/** Rule schemes the no-parameter Bogotá answer may carry. */
export type Esquema =
  | {
      tipo: 'par-impar';
      festivos: 'sin-medida';
      restringidosDiaPar: Digito[];
      restringidosDiaImpar: Digito[];
    }
  | {
      tipo: 'rotacion';
      festivos: 'sin-medida';
      pares: [Digito, Digito][];
      diasQueAvanzan: DiaIso[];
      ancla: { fecha: string; par: [Digito, Digito] };
    }
  | { tipo: 'exento' };

/** A rule in the shape installed apps read from the no-parameter answer. */
export type ReglaPicoYPlaca = {
  vehiculo: 'particular' | 'taxi' | 'moto';
  vigenteDesde: Fecha;
  fuente: { nombre: string; url: `https://${string}` };
  calendario?: string;
  horario?: Horario;
  esquema: Esquema;
};

const DECRETO_652 = 'https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872';
const VIGENTE_DESDE = '2025-12-22';

/**
 * Bogotá's pico y placa as data, so the phone can answer for a plate digit that
 * never leaves it. Change it when a decree or the Secretaría de Movilidad's
 * calendar changes, and set `revisado` to the day it was checked. Days are ISO
 * weekdays (1 Monday … 7 Sunday); `festivos: 'sin-medida'` lifts the rule on
 * Colombian holidays.
 */
export const PICO_Y_PLACA: {
  ciudad: string;
  revisado: Fecha;
  reglas: ReglaPicoYPlaca[];
} = {
  ciudad: 'Bogotá',
  revisado: '2026-11-30',
  reglas: [
    {
      vehiculo: 'particular',
      vigenteDesde: VIGENTE_DESDE,
      fuente: {
        nombre: 'Decreto Distrital 652 de 2025, artículos 226, 227 y 230',
        url: DECRETO_652,
      },
      calendario:
        'https://bogota.gov.co/mi-ciudad/movilidad/pico-y-placa-en-bogota-vehiculos-particulares-1-31-octubre-de-2026',
      horario: { dias: [1, 2, 3, 4, 5], desde: '06:00', hasta: '21:00' },
      esquema: {
        tipo: 'par-impar',
        festivos: 'sin-medida',
        restringidosDiaPar: [1, 2, 3, 4, 5],
        restringidosDiaImpar: [6, 7, 8, 9, 0],
      },
    },
    {
      vehiculo: 'taxi',
      vigenteDesde: VIGENTE_DESDE,
      fuente: { nombre: 'Decreto Distrital 652 de 2025, artículos 260 y 261', url: DECRETO_652 },
      calendario:
        'https://bogota.gov.co/mi-ciudad/movilidad/movilidad-pico-y-placa-taxis-en-bogota-del-1-al-31-de-octubre-de-2026',
      horario: { dias: [1, 2, 3, 4, 5, 6], desde: '05:30', hasta: '21:00' },
      esquema: {
        tipo: 'rotacion',
        festivos: 'sin-medida',
        pares: [
          [1, 2],
          [3, 4],
          [5, 6],
          [7, 8],
          [9, 0],
        ],
        diasQueAvanzan: [1, 2, 3, 4, 5, 6],
        ancla: { fecha: '2026-10-01', par: [5, 6] },
      },
    },
    {
      vehiculo: 'moto',
      vigenteDesde: VIGENTE_DESDE,
      fuente: {
        nombre: 'Decreto Distrital 652 de 2025, artículo 230, numeral 11',
        url: DECRETO_652,
      },
      esquema: { tipo: 'exento' },
    },
  ],
};
