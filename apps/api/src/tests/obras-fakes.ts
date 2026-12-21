import type { ConsultaObras, FilaObra, ObrasDeps } from '../obras/types.js';

export const sinObras: ObrasDeps = { buscar: async () => [] };

export function filaObra(parcial: Partial<FilaObra> = {}): FilaObra {
  return {
    id_contrato: 'CO1.PCCNTR.1047102',
    objeto_del_contrato: 'MANTENIMIENTO Y REPARACIONES LOCATIVAS DE LAS CORREGIDURIAS',
    descripcion_del_proceso: 'CONTRATAR EL MANTENIMIENTO',
    nombre_entidad: 'ALCALDIA MUNICIPIO DE IBAGUE',
    ciudad: 'Ibagué',
    departamento: 'Tolima',
    estado_contrato: 'En ejecución',
    valor_del_contrato: '42299433',
    valor_pagado: '0',
    fecha_de_inicio_del_contrato: '2019-07-26T18:00:00.000',
    fecha_de_fin_del_contrato: '2019-10-15T12:00:00.000',
    proveedor_adjudicado: 'SIPCO SAS',
    urlproceso:
      'https://community.secop.gov.co/Public/Tendering/OpportunityDetail/Index?noticeUID=CO1.NTC.876109',
    source_updated_at: new Date('2026-11-30T09:00:00Z'),
    ...parcial,
  };
}

export function conObras(filas: FilaObra[], vistas: ConsultaObras[] = []): ObrasDeps {
  return {
    buscar: async (consulta) => {
      vistas.push(consulta);
      return filas;
    },
  };
}
