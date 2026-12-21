export type FilaClinica = {
  codigohabilitacionsede: string;
  codigoprestador: string | null;
  nombreprestador: string | null;
  nombresede: string | null;
  numeroidentificacion: string | null;
  naturalezajuridica: string | null;
  ese: string | null;
  departamentodededesc: string | null;
  municipiosededesc: string | null;
  direcci_nsede: string | null;
  claseprestador: string | null;
  t_lefonosede: string | null;
  latitud: number | null;
  longitud: number | null;
};

export type Clinica = {
  id: string;
  codigoPrestador: string | null;
  prestador: string;
  sede: string | null;
  nit: string | null;
  direccion: string | null;
  municipio: string | null;
  departamento: string | null;
  clase: string | null;
  naturaleza: string | null;
  ese: boolean;
  habilitada: true;
  servicios: null;
  urlReps: string;
  telefono?: string;
  latitud?: number;
  longitud?: number;
};

export type ConsultaClinicas =
  | { tipo: 'numero'; numero: string; nit: string | null; municipio: string | null }
  | { tipo: 'nombre'; palabras: string[]; municipio: string | null };

export type Corte = { corte: string | null; filas: FilaClinica[] };

export type ClinicasDeps = {
  buscar: (consulta: ConsultaClinicas) => Promise<Corte | null>;
  sede: (id: string) => Promise<Corte | null>;
};
