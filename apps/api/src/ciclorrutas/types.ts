export type FilaCiclorruta = {
  codigo: string;
  coordenadas: unknown;
};

export type Ciclorruta = {
  id: string;
  coordenadas: [number, number][];
};

export type CiclorrutasDeps = {
  version: () => Promise<Date | null>;
  filas: () => Promise<FilaCiclorruta[]>;
};
