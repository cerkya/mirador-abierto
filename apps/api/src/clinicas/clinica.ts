import { texto } from '../secop/limpieza.js';
import type { Clinica, FilaClinica } from './types.js';

export const URL_REPS =
  'https://prestadores.minsalud.gov.co/habilitacion/consultas/habilitados_reps.aspx';

const MESES = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const CORTE = /\b([A-Z][a-z]{2})\s+(\d{1,2})\s+(\d{4})\b/;

export function fechaCorte(valor: string | null): string | null {
  const m = CORTE.exec(valor ?? '');
  const mes = m ? MESES.indexOf(m[1]) + 1 : 0;
  if (!m || mes === 0) return null;
  return `${m[3]}-${String(mes).padStart(2, '0')}-${m[2].padStart(2, '0')}`;
}

function contacto(fila: FilaClinica): Pick<Clinica, 'telefono' | 'latitud' | 'longitud'> {
  if (texto(fila.numeroidentificacion) === null) return {};
  const telefono = texto(fila.t_lefonosede);
  const ubicada = fila.latitud !== null && fila.longitud !== null;
  return {
    ...(telefono === null ? {} : { telefono }),
    ...(ubicada ? { latitud: fila.latitud as number, longitud: fila.longitud as number } : {}),
  };
}

export function armarClinica(fila: FilaClinica): Clinica | null {
  const sede = texto(fila.nombresede);
  const prestador = texto(fila.nombreprestador) ?? sede;
  if (!prestador) return null;
  return {
    id: fila.codigohabilitacionsede,
    codigoPrestador: texto(fila.codigoprestador),
    prestador,
    sede: sede?.toUpperCase() === prestador.toUpperCase() ? null : sede,
    nit: texto(fila.numeroidentificacion),
    direccion: texto(fila.direcci_nsede),
    municipio: texto(fila.municipiosededesc),
    departamento: texto(fila.departamentodededesc),
    clase: texto(fila.claseprestador),
    naturaleza: texto(fila.naturalezajuridica),
    ese: texto(fila.ese)?.toUpperCase() === 'SI',
    habilitada: true,
    servicios: null,
    urlReps: URL_REPS,
    ...contacto(fila),
  };
}
