export type FilaLugar = {
  codigo: string;
  nombre: string;
  tipo: string;
  latitud: number;
  longitud: number;
  radio: number | null;
  alias: string[];
};

export type Lugar = {
  id: string;
  nombre: string;
  tipo: string;
  lat: number;
  lon: number;
  radio?: number;
  alias?: string[];
};

export type LugaresDeps = {
  version: () => Promise<Date | null>;
  filas: () => Promise<FilaLugar[]>;
};
