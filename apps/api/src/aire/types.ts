export type CategoriaIca =
  | 'buena'
  | 'aceptable'
  | 'danina-grupos-sensibles'
  | 'danina'
  | 'muy-danina'
  | 'peligrosa';

export type EstacionAire = {
  id: string;
  nombre: string;
  lat: number;
  lon: number;
  pm25: number;
  hora: string;
  ica: number;
  categoria: CategoriaIca;
};

export type LecturaAire = Omit<EstacionAire, 'ica' | 'categoria'> & { medidaEn: number };

export type AireDeps = {
  descargar: () => Promise<unknown>;
};
