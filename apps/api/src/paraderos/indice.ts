import { armarParadero } from './catalogo.js';
import type { Paradero, ParaderosDeps } from './types.js';

export type IndiceParaderos = {
  version: number;
  porId: Map<string, Paradero>;
  troncalPorEstacion: Map<string, Paradero>;
};

/** The stop code after the `troncal-` or `zonal-` prefix of a catalogue id. */
export function codigoDe(paradero: Paradero): string {
  return paradero.id.slice(paradero.id.indexOf('-') + 1);
}

/** The GTFS station number of a troncal stop: its `num_est` without leading zeros. */
export function estacionDe(paradero: Paradero): string {
  return codigoDe(paradero).replace(/^0+/, '');
}

/** The OpenTripPlanner id of a troncal station in the `tm` feed. */
export function idEstacionOtp(paradero: Paradero): string {
  return `tm:${estacionDe(paradero)}`;
}

/** Indexes the stops catalogue by id and by GTFS station, rebuilt only when the stop import changes. */
export function createIndiceParaderos(deps: ParaderosDeps) {
  let indice: IndiceParaderos | null = null;
  return async function indiceParaderos(): Promise<IndiceParaderos | null> {
    const version = await deps.version();
    if (!version) return null;
    if (indice?.version !== version.getTime()) {
      const porId = new Map<string, Paradero>();
      const troncalPorEstacion = new Map<string, Paradero>();
      for (const fila of await deps.filas()) {
        const paradero = armarParadero(fila);
        if (!paradero) continue;
        porId.set(paradero.id, paradero);
        if (paradero.tipo === 'troncal') troncalPorEstacion.set(estacionDe(paradero), paradero);
      }
      indice = { version: version.getTime(), porId, troncalPorEstacion };
    }
    return indice;
  };
}
