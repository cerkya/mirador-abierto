import { createCatalogoVersionado, empaquetarLista } from '../http/catalogo-versionado.js';
import type { FilaParadero, Paradero, ParaderosDeps } from './types.js';

const DECIMALES = 1e6;

function redondear(valor: number): number {
  return Math.round(valor * DECIMALES) / DECIMALES;
}

function coordenadasValidas(fila: FilaParadero): boolean {
  return (
    Number.isFinite(fila.latitud) &&
    Number.isFinite(fila.longitud) &&
    Math.abs(fila.latitud) <= 90 &&
    Math.abs(fila.longitud) <= 180
  );
}

function texto(valor: string | null): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  return limpio ? limpio : null;
}

export function armarParadero(fila: FilaParadero): Paradero | null {
  const nombre = texto(fila.nombre);
  if (!nombre || !coordenadasValidas(fila)) return null;
  const direccion = texto(fila.direccion);
  return {
    id: `${fila.tipo}-${fila.codigo.trim()}`,
    nombre,
    tipo: fila.tipo,
    lat: redondear(fila.latitud),
    lon: redondear(fila.longitud),
    ...(direccion ? { direccion } : {}),
  };
}

function orden(a: Paradero, b: Paradero): number {
  if (a.tipo !== b.tipo) return a.tipo === 'troncal' ? -1 : 1;
  return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
}

/** Serves the gzipped stops file, rebuilt only when the latest stop import changes. */
export function createCatalogoParaderos(deps: ParaderosDeps) {
  return createCatalogoVersionado(deps.version, async (generado) => {
    const paraderos = (await deps.filas())
      .map(armarParadero)
      .filter((p): p is Paradero => p !== null)
      .sort(orden);
    return empaquetarLista('paraderos', paraderos, generado);
  });
}
