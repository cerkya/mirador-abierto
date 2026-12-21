export type TipoParadero = 'troncal' | 'zonal';

export type FilaParadero = {
  codigo: string;
  tipo: TipoParadero;
  nombre: string;
  direccion: string | null;
  latitud: number;
  longitud: number;
};

export type Paradero = {
  id: string;
  nombre: string;
  tipo: TipoParadero;
  lat: number;
  lon: number;
  direccion?: string;
};

export type ParaderosDeps = {
  version: () => Promise<Date | null>;
  filas: () => Promise<FilaParadero[]>;
};
