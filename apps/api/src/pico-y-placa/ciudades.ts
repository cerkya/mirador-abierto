import {
  type DiaIso,
  type Digito,
  type Esquema,
  type Fecha,
  type HoraMinuto,
  type Horario,
  PICO_Y_PLACA,
  type ReglaPicoYPlaca,
} from './reglas.js';

/** One restricted window of a day. */
export type Franja = { desde: HoraMinuto; hasta: HoraMinuto };

/** Several restricted windows on the same days, in order and not overlapping. */
export type HorarioPorFranjas = { dias: DiaIso[]; franjas: [Franja, ...Franja[]] };

/**
 * A fixed weekday table: `porDia` maps an ISO weekday ('1' Monday … '7' Sunday)
 * to the digits restricted that day; a missing weekday is unrestricted. `digito`
 * says which plate digit counts.
 */
export type EsquemaDiaFijo = {
  tipo: 'dia-fijo';
  festivos: 'sin-medida';
  digito: 'ultimo' | 'primero';
  porDia: Partial<Record<`${DiaIso}`, Digito[]>>;
};

/**
 * A rule as `?municipio=` serves it: the Bogotá shape plus `vigenteHasta` (last
 * day in force), several `franjas` a day and the `dia-fijo` scheme.
 */
export type ReglaMunicipal = Omit<ReglaPicoYPlaca, 'horario' | 'esquema'> & {
  vigenteHasta?: Fecha;
  horario?:
    | (Horario & { franjas?: never })
    | (HorarioPorFranjas & { desde?: never; hasta?: never });
  esquema: Esquema | EsquemaDiaFijo;
};

/**
 * One town's rule set. `municipio` is its main DIVIPOLA code and `municipios`
 * every code it covers, the main one included (e.g. a metro area).
 */
export type ConjuntoPicoYPlaca = {
  ciudad: string;
  revisado: Fecha;
  reglas: ReglaMunicipal[];
  municipio: string;
  municipios: [string, ...string[]];
};

const DECRETO_0212_CUCUTA = 'https://cucuta.gov.co/wp-content/uploads/2024/04/DTO.-0212-2024.pdf';

const ESQUEMA_CUCUTA: EsquemaDiaFijo = {
  tipo: 'dia-fijo',
  festivos: 'sin-medida',
  digito: 'ultimo',
  porDia: { 1: [1, 2], 2: [3, 4], 3: [5, 6], 4: [7, 8], 5: [9, 0] },
};

const HORARIO_CUCUTA: HorarioPorFranjas = {
  dias: [1, 2, 3, 4, 5],
  franjas: [
    { desde: '07:00', hasta: '08:30' },
    { desde: '11:30', hasta: '14:30' },
    { desde: '17:30', hasta: '19:30' },
  ],
};

const ALCANCE_CUCUTA =
  'vehículos matriculados en Cúcuta, Los Patios, Villa del Rosario y El Zulia, dentro del perímetro de la Diagonal Santander, la Avenida 8, la Calle 1, la Avenida 10, la Calle 17 y la Avenida Cero';

const CUCUTA: ConjuntoPicoYPlaca = {
  ciudad: 'Cúcuta',
  revisado: '2026-12-09',
  reglas: [
    {
      vehiculo: 'particular',
      vigenteDesde: '2024-04-26',
      fuente: {
        nombre: `Decreto 0212 de 2024 de San José de Cúcuta, artículos tercero, cuarto y noveno; ${ALCANCE_CUCUTA}`,
        url: DECRETO_0212_CUCUTA,
      },
      horario: HORARIO_CUCUTA,
      esquema: ESQUEMA_CUCUTA,
    },
    {
      vehiculo: 'moto',
      vigenteDesde: '2024-04-26',
      fuente: {
        nombre: `Decreto 0212 de 2024 de San José de Cúcuta, artículos tercero, cuarto (parágrafo primero) y noveno; ${ALCANCE_CUCUTA}`,
        url: DECRETO_0212_CUCUTA,
      },
      horario: HORARIO_CUCUTA,
      esquema: ESQUEMA_CUCUTA,
    },
  ],
  municipio: '54001',
  municipios: ['54001', '54261', '54405', '54874'],
};

/**
 * Every town's pico y placa served under `?municipio=`, Bogotá first. Add a set
 * only from a decree whose text was read on an official site, and cite it on
 * every rule.
 */
export const CONJUNTOS_PICO_Y_PLACA: readonly ConjuntoPicoYPlaca[] = [
  { ...PICO_Y_PLACA, municipio: '11001', municipios: ['11001'] },
  CUCUTA,
];

/** The set that covers a DIVIPOLA code, if any. */
export function conjuntoDe(
  conjuntos: readonly ConjuntoPicoYPlaca[],
  municipio: string,
): ConjuntoPicoYPlaca | undefined {
  return conjuntos.find((c) => c.municipios.includes(municipio));
}

/** Every covered town with its set's city, sorted by city and then by code. */
export function ciudadesDe(
  conjuntos: readonly ConjuntoPicoYPlaca[],
): { municipio: string; ciudad: string }[] {
  return conjuntos
    .flatMap((c) => c.municipios.map((municipio) => ({ municipio, ciudad: c.ciudad })))
    .sort(
      (a, b) => a.ciudad.localeCompare(b.ciudad, 'es') || a.municipio.localeCompare(b.municipio),
    );
}
