import { createCatalogoVersionado, empaquetarLista } from '../http/catalogo-versionado.js';
import { FUENTES_WIFI, PUBLICADORES_WIFI } from './fuentes.js';
import type { FilaWifi, PuntoWifi, WifiDeps } from './types.js';

const DECIMALES = 1e6;
const RADIO_TIERRA_M = 6_371_008.8;
const REPETIDO_M = 25;

function redondear(valor: number): number {
  return Math.round(valor * DECIMALES) / DECIMALES;
}

function texto(valor: string | null): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  return limpio ? limpio : null;
}

function coordenadasValidas(fila: FilaWifi): boolean {
  return (
    Number.isFinite(fila.latitud) &&
    Number.isFinite(fila.longitud) &&
    Math.abs(fila.latitud) <= 90 &&
    Math.abs(fila.longitud) <= 180
  );
}

export function armarPunto(fila: FilaWifi): PuntoWifi | null {
  const nombre = texto(fila.nombre);
  const fuente = PUBLICADORES_WIFI.get(fila.fuente);
  if (!nombre || !fuente || !coordenadasValidas(fila)) return null;
  const direccion = texto(fila.direccion);
  return {
    id: fila.codigo.trim(),
    nombre,
    lat: redondear(fila.latitud),
    lon: redondear(fila.longitud),
    ...(direccion ? { direccion } : {}),
    fuente,
  };
}

function metros(a: FilaWifi, b: FilaWifi): number {
  const rad = Math.PI / 180;
  const dLat = (b.latitud - a.latitud) * rad;
  const dLon = (b.longitud - a.longitud) * rad;
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(a.latitud * rad) * Math.cos(b.latitud * rad) * Math.sin(dLon / 2) ** 2;
  return 2 * RADIO_TIERRA_M * Math.asin(Math.sqrt(h));
}

/** Drops a department point that repeats, within 25 m, a point a city source already lists. */
export function sinRepetidosDepartamentales(filas: FilaWifi[]): FilaWifi[] {
  const ciudad = filas.filter((f) => FUENTES_WIFI[f.fuente] === 'ciudad');
  return filas.filter(
    (f) =>
      FUENTES_WIFI[f.fuente] !== 'departamento' || !ciudad.some((c) => metros(c, f) <= REPETIDO_M),
  );
}

/** Serves the gzipped free wifi points of every source, rebuilt only when a wifi import changes. */
export function createCatalogoWifi(deps: WifiDeps) {
  return createCatalogoVersionado(deps.version, async (generado) => {
    const validas = (await deps.filas()).filter((f) => armarPunto(f) !== null);
    const puntos = sinRepetidosDepartamentales(validas)
      .map(armarPunto)
      .filter((p): p is PuntoWifi => p !== null)
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
    return empaquetarLista('puntos', puntos, generado);
  });
}
