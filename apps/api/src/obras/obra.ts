import { enlace, fecha, monto, texto } from '../secop/limpieza.js';
import type { FilaObra, Obra } from './types.js';

function instante(valor: Date | string | null): string | null {
  if (valor === null) return null;
  const d = new Date(valor);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

export function armarObra(fila: FilaObra): Obra | null {
  const objeto = texto(fila.objeto_del_contrato) ?? texto(fila.descripcion_del_proceso);
  if (!objeto) return null;
  return {
    id: fila.id_contrato,
    objeto,
    entidad: texto(fila.nombre_entidad),
    ciudad: texto(fila.ciudad),
    departamento: texto(fila.departamento),
    estado: texto(fila.estado_contrato),
    valor: monto(fila.valor_del_contrato),
    pagado: monto(fila.valor_pagado),
    inicio: fecha(fila.fecha_de_inicio_del_contrato),
    fin: fecha(fila.fecha_de_fin_del_contrato),
    contratista: texto(fila.proveedor_adjudicado),
    url: enlace(fila.urlproceso),
    actualizado: instante(fila.source_updated_at),
  };
}
