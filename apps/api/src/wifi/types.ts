export type FilaWifi = {
  codigo: string;
  nombre: string;
  direccion: string | null;
  latitud: number;
  longitud: number;
  fuente: string;
};

export type PuntoWifi = {
  id: string;
  nombre: string;
  lat: number;
  lon: number;
  direccion?: string;
  fuente: string;
};

export type WifiDeps = {
  version: () => Promise<Date | null>;
  filas: () => Promise<FilaWifi[]>;
};
