export type FilaObra = {
  id_contrato: string;
  objeto_del_contrato: string | null;
  descripcion_del_proceso: string | null;
  nombre_entidad: string | null;
  ciudad: string | null;
  departamento: string | null;
  estado_contrato: string | null;
  valor_del_contrato: string | null;
  valor_pagado: string | null;
  fecha_de_inicio_del_contrato: string | null;
  fecha_de_fin_del_contrato: string | null;
  proveedor_adjudicado: string | null;
  urlproceso: string | null;
  source_updated_at: Date | string | null;
};

export type Obra = {
  id: string;
  objeto: string;
  entidad: string | null;
  ciudad: string | null;
  departamento: string | null;
  estado: string | null;
  valor: number | null;
  pagado: number | null;
  inicio: string | null;
  fin: string | null;
  contratista: string | null;
  url: string | null;
  actualizado: string | null;
};

export type ConsultaObras =
  | { tipo: 'ciudad'; ciudad: string; texto: string | null }
  | { tipo: 'ids'; ids: string[] };

export type ObrasDeps = {
  buscar: (consulta: ConsultaObras) => Promise<FilaObra[]>;
};
