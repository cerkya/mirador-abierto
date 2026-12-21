import type { ClinicasDeps, ConsultaClinicas, Corte, FilaClinica } from '../clinicas/types.js';

export const sinClinicas: ClinicasDeps = { buscar: async () => null, sede: async () => null };

export const CORTE = 'Fecha corte REPS: Mar 12 2026  3:11PM';

export function filaClinica(parcial: Partial<FilaClinica> = {}): FilaClinica {
  return {
    codigohabilitacionsede: '910010001901',
    codigoprestador: '9100100019',
    nombreprestador: 'E.S.E. HOSPITAL SAN RAFAEL DE LETICIA',
    nombresede: 'E.S.E. HOSPITAL SAN RAFAEL',
    numeroidentificacion: '838000096',
    naturalezajuridica: 'Pública',
    ese: 'SI',
    departamentodededesc: 'Amazonas',
    municipiosededesc: 'LETICIA',
    direcci_nsede: 'CRA 10  # 13-78',
    claseprestador: 'Instituciones Prestadoras de Servicios de Salud - IPS',
    t_lefonosede: null,
    latitud: null,
    longitud: null,
    ...parcial,
  };
}

export function conClinicas(
  filas: FilaClinica[],
  vistas: (ConsultaClinicas | string)[] = [],
  corte: string | null = CORTE,
): ClinicasDeps {
  const resultado = (): Corte => ({ corte, filas });
  return {
    buscar: async (consulta) => {
      vistas.push(consulta);
      return resultado();
    },
    sede: async (id) => {
      vistas.push(id);
      return resultado();
    },
  };
}
