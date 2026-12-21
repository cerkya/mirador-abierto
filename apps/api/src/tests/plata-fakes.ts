import type { ConsultaPlata, DatosPlata, MayorCrudo, PlataDeps } from '../plata/types.js';

export const sinPlata: PlataDeps = { resumir: async () => null, version: async () => null };

export const IMPORTADO_SECOP = new Date('2026-11-29T05:00:00Z');

export function mayorCrudo(parcial: Partial<MayorCrudo> = {}): MayorCrudo {
  return {
    id_contrato: 'CO1.PCCNTR.1',
    objeto_del_contrato: 'CONSTRUCCION  DE LA\nVIA',
    descripcion_del_proceso: 'CONTRATAR LA VIA',
    nombre_entidad: 'ALCALDIA DE IBAGUE',
    proveedor_adjudicado: 'SIPCO SAS',
    valor_del_contrato: '1500.6',
    fecha_de_firma: '2026-03-01T18:00:00.000',
    urlproceso: 'https://community.secop.gov.co/x',
    ...parcial,
  };
}

export function datosPlata(parcial: Partial<DatosPlata> = {}): DatosPlata {
  return {
    ciudad: 'Ibagué',
    departamento: 'Tolima',
    contratos: 9413,
    total: '693709121468.4',
    porTipo: [{ nombre: 'Prestación de servicios', total: '10.5', contratos: 3 }],
    porEntidad: [{ nombre: 'ALCALDIA DE IBAGUE', total: '10', contratos: 3 }],
    mayores: [mayorCrudo()],
    otras: ['Ibagué rural'],
    ...parcial,
  };
}

export function conPlata(
  datos: DatosPlata | null,
  vistas: ConsultaPlata[] = [],
  version: Date | null = IMPORTADO_SECOP,
): PlataDeps {
  return {
    version: async () => version,
    resumir: async (consulta) => {
      vistas.push(consulta);
      return datos;
    },
  };
}
