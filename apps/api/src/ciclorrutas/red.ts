import { createCatalogoVersionado, empaquetarLista } from '../http/catalogo-versionado.js';
import type { Ciclorruta, CiclorrutasDeps, FilaCiclorruta } from './types.js';

export const FUENTE_CICLORRUTAS = 'bogota-red-biciusuarios';

function punto(valor: unknown): [number, number] | null {
  if (!Array.isArray(valor) || valor.length !== 2) return null;
  const [lon, lat] = valor;
  if (typeof lon !== 'number' || typeof lat !== 'number') return null;
  if (!Number.isFinite(lon) || !Number.isFinite(lat)) return null;
  if (Math.abs(lon) > 180 || Math.abs(lat) > 90) return null;
  return [lon, lat];
}

/** The `/v1/ciclorrutas` entry of a stored row, or null when it holds no two valid points. */
export function armarCiclorruta(fila: FilaCiclorruta): Ciclorruta | null {
  if (!Array.isArray(fila.coordenadas) || fila.coordenadas.length < 2) return null;
  const coordenadas = fila.coordenadas.map(punto);
  if (coordenadas.some((p) => p === null)) return null;
  return { id: fila.codigo, coordenadas: coordenadas as [number, number][] };
}

/** Serves the gzipped bike lane network, rebuilt only when a lanes import changes. */
export function createCatalogoCiclorrutas(deps: CiclorrutasDeps) {
  return createCatalogoVersionado(deps.version, async (generado) => {
    const ciclorrutas = (await deps.filas())
      .map(armarCiclorruta)
      .filter((l): l is Ciclorruta => l !== null)
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    return empaquetarLista('ciclorrutas', ciclorrutas, generado);
  });
}
