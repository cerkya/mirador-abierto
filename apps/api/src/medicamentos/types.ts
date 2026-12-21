export type FilaRegistro = {
  registro: string;
  producto: string | null;
  titular: string | null;
  estadoregistro: string | null;
  vencimientos: string[];
  principios: string[];
  forma: string | null;
  via: string | null;
  presentaciones: string[];
};

export type EstadoRegistro = 'vigente' | 'vencido' | 'otro';

export type ItemCatalogo = {
  registro: string;
  producto: string;
  titular: string;
  estado: EstadoRegistro;
  vence: string | null;
  principios: string[];
  forma: string | null;
  via: string | null;
  presentaciones: string[];
};

export type MedicamentosDeps = {
  version: () => Promise<Date | null>;
  filas: () => Promise<FilaRegistro[]>;
};
