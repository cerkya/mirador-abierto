import { textoDe } from '../secop/limpieza.js';
import type { ConsultaObras } from './types.js';

export const MAX_IDS = 50;
const ID_CONTRATO = /^CO1\.PCCNTR\.\d{1,12}$/;

export function parseConsultaObras(query: {
  ciudad?: string;
  q?: string;
  ids?: string;
}): ConsultaObras | null {
  if (query.ids !== undefined) {
    if (query.ciudad !== undefined || query.q !== undefined) return null;
    const ids = [...new Set(query.ids.split(',').map((id) => id.trim()))];
    if (ids.length > MAX_IDS || !ids.every((id) => ID_CONTRATO.test(id))) return null;
    return { tipo: 'ids', ids };
  }
  const ciudad = textoDe(query.ciudad, 3);
  if (!ciudad) return null;
  if (query.q === undefined) return { tipo: 'ciudad', ciudad, texto: null };
  const texto = textoDe(query.q, 3);
  return texto ? { tipo: 'ciudad', ciudad, texto } : null;
}
