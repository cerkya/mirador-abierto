export type ConsultaPlata = { ciudad: string; anio: number };

export type GrupoCrudo = { nombre: string | null; total: string | null; contratos: number };

export type MayorCrudo = {
  id_contrato: string;
  objeto_del_contrato: string | null;
  descripcion_del_proceso: string | null;
  nombre_entidad: string | null;
  proveedor_adjudicado: string | null;
  valor_del_contrato: string | null;
  fecha_de_firma: string | null;
  urlproceso: string | null;
};

export type DatosPlata = {
  ciudad: string;
  departamento: string | null;
  contratos: number;
  total: string | null;
  porTipo: GrupoCrudo[];
  porEntidad: GrupoCrudo[];
  mayores: MayorCrudo[];
  otras: string[];
};

export type Plata = {
  ciudad: string;
  departamento: string | null;
  anio: number;
  total: number;
  contratos: number;
  porTipo: { tipo: string; total: number; contratos: number }[];
  porEntidad: { entidad: string | null; total: number; contratos: number }[];
  mayores: {
    id: string;
    objeto: string;
    entidad: string | null;
    contratista: string | null;
    valor: number;
    firma: string | null;
    url: string | null;
  }[];
};

export type RespuestaPlata = { plata: Plata | null; otras: string[] };

export type PlataDeps = {
  resumir: (consulta: ConsultaPlata) => Promise<DatosPlata | null>;
  version: () => Promise<Date | null>;
};
