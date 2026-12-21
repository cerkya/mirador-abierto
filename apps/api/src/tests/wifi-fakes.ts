import type { FilaWifi, WifiDeps } from '../wifi/types.js';

export const sinWifi: WifiDeps = {
  version: async () => null,
  filas: async () => [],
};

export const IMPORTADO_WIFI = new Date('2026-11-30T07:00:00Z');

export function filaWifi(parcial: Partial<FilaWifi> = {}): FilaWifi {
  return {
    codigo: '41',
    nombre: 'Parque de los Novios',
    direccion: 'Calle 63 # 45-10',
    latitud: 4.65812345,
    longitud: -74.07198765,
    fuente: 'bogota-zonas-wifi',
    ...parcial,
  };
}

export function conWifi(filas: FilaWifi[], version: Date | null = IMPORTADO_WIFI): WifiDeps {
  return { version: async () => version, filas: async () => filas };
}
