import type { LecturaAire } from './types.js';

const HORA_BOGOTA = /^(\d{4}-\d{2}-\d{2}) (\d{2}:\d{2})$/;
const DECIMALES = 1e6;

type Registro = Record<string, unknown>;

function esRegistro(valor: unknown): valor is Registro {
  return typeof valor === 'object' && valor !== null && !Array.isArray(valor);
}

function numero(valor: unknown): number | null {
  if (typeof valor !== 'string' || !/^-?\d+(,\d+)?$|^-?\d+(\.\d+)?$/.test(valor.trim()))
    return null;
  return Number(valor.trim().replace(',', '.'));
}

function coordenada(valor: unknown, limite: number): number | null {
  const n = typeof valor === 'string' ? Number(valor) : Number.NaN;
  if (!Number.isFinite(n) || Math.abs(n) > limite) return null;
  return Math.round(n * DECIMALES) / DECIMALES;
}

function lectura(estacion: Registro): LecturaAire | null {
  if (estacion.Active !== 1 || !Array.isArray(estacion.monitors)) return null;
  const monitor = estacion.monitors.find((m) => esRegistro(m) && m.Pollutantname === 'PM2_5');
  if (!esRegistro(monitor)) return null;
  const pm25 = numero(monitor.value);
  const hora = typeof monitor.DateVal === 'string' ? HORA_BOGOTA.exec(monitor.DateVal) : null;
  const lat = coordenada(estacion.latitude, 90);
  const lon = coordenada(estacion.longitude, 180);
  const nombre = typeof estacion.name === 'string' ? estacion.name.replace(/\s+/g, ' ').trim() : '';
  if (pm25 === null || pm25 < 0 || !hora || lat === null || lon === null || !nombre) return null;
  if (typeof estacion.serialCode !== 'number') return null;
  const iso = `${hora[1]}T${hora[2]}:00-05:00`;
  const medidaEn = Date.parse(iso);
  if (!Number.isFinite(medidaEn)) return null;
  return { id: `rmcab-${estacion.serialCode}`, nombre, lat, lon, pm25, hora: iso, medidaEn };
}

/**
 * Reads the station list behind RMCAB's public map (`/ajax/getAllStations/`): each
 * active station's latest hourly PM2.5, whose hour is Bogotá local time.
 */
export function leerRmcab(cuerpo: unknown): LecturaAire[] | null {
  if (!Array.isArray(cuerpo)) return null;
  return cuerpo
    .filter(esRegistro)
    .map(lectura)
    .filter((l): l is LecturaAire => l !== null);
}
