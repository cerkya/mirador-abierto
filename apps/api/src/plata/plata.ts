import { enlace, fecha, monto, texto } from '../secop/limpieza.js';
import type { DatosPlata, MayorCrudo, Plata, RespuestaPlata } from './types.js';

function armarMayor(fila: MayorCrudo): Plata['mayores'][number] | null {
  const objeto = texto(fila.objeto_del_contrato) ?? texto(fila.descripcion_del_proceso);
  const valor = monto(fila.valor_del_contrato);
  if (!objeto || valor === null) return null;
  return {
    id: fila.id_contrato,
    objeto,
    entidad: texto(fila.nombre_entidad),
    contratista: texto(fila.proveedor_adjudicado),
    valor,
    firma: fecha(fila.fecha_de_firma),
    url: enlace(fila.urlproceso),
  };
}

export function armarPlata(datos: DatosPlata | null, anio: number): RespuestaPlata {
  if (!datos) return { plata: null, otras: [] };
  return {
    plata: {
      ciudad: datos.ciudad,
      departamento: texto(datos.departamento),
      anio,
      total: monto(datos.total) ?? 0,
      contratos: datos.contratos,
      porTipo: datos.porTipo.map((g) => ({
        tipo: texto(g.nombre) ?? 'Sin definir',
        total: monto(g.total) ?? 0,
        contratos: g.contratos,
      })),
      porEntidad: datos.porEntidad.map((g) => ({
        entidad: texto(g.nombre),
        total: monto(g.total) ?? 0,
        contratos: g.contratos,
      })),
      mayores: datos.mayores.map(armarMayor).filter((m) => m !== null),
    },
    otras: datos.otras,
  };
}
