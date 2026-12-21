import type { AireDeps } from '../aire/types.js';

export const sinAire: AireDeps = {
  descargar: async () => {
    throw new Error('sin red');
  },
};

export const AHORA = new Date('2026-11-30T19:20:00-05:00');

type Monitor = { Pollutantname: string | null; value: string | null; DateVal: string };

export function estacionRmcab(
  serialCode: number,
  pm25: string | null,
  parcial: Record<string, unknown> = {},
  dateVal = '2026-11-30 19:00',
) {
  const monitores: Monitor[] = [
    { Pollutantname: 'PM10', value: '39,9', DateVal: dateVal },
    { Pollutantname: null, value: '72,7', DateVal: dateVal },
  ];
  if (pm25 !== null) monitores.push({ Pollutantname: 'PM2_5', value: pm25, DateVal: dateVal });
  return {
    serialCode,
    name: `Estacion ${serialCode}`,
    latitude: '4.62505',
    longitude: '-74.16133333333335',
    Active: 1,
    DateVal: dateVal,
    monitors: monitores,
    ...parcial,
  };
}

export function conRmcab(...respuestas: (unknown | Error)[]): AireDeps & { llamadas: number } {
  const deps = {
    llamadas: 0,
    descargar: async () => {
      const r = respuestas[Math.min(deps.llamadas, respuestas.length - 1)];
      deps.llamadas += 1;
      if (r instanceof Error) throw r;
      return r;
    },
  };
  return deps;
}
