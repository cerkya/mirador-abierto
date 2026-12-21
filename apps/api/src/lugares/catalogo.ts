import { createCatalogoVersionado, empaquetarLista } from '../http/catalogo-versionado.js';
import type { FilaLugar, Lugar, LugaresDeps } from './types.js';

export const FUENTE_LUGARES = 'osm-lugares-bogota';

const DECIMALES = 1e6;

function redondear(valor: number): number {
  return Math.round(valor * DECIMALES) / DECIMALES;
}

/** The `/v1/lugares` row of a `lugares` table row: `radio` and `alias` only when present. */
export function armarLugar(fila: FilaLugar): Lugar {
  return {
    id: fila.codigo,
    nombre: fila.nombre,
    tipo: fila.tipo,
    lat: redondear(fila.latitud),
    lon: redondear(fila.longitud),
    ...(fila.radio !== null ? { radio: fila.radio } : {}),
    ...(fila.alias.length > 0 ? { alias: fila.alias } : {}),
  };
}

/** Serves the gzipped places file, rebuilt only when a places import changes. */
export function createCatalogoLugares(deps: LugaresDeps) {
  return createCatalogoVersionado(deps.version, async (generado) => {
    const lugares = (await deps.filas())
      .map(armarLugar)
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    return empaquetarLista('lugares', lugares, generado);
  });
}
