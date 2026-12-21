import { sql } from 'drizzle-orm';

export const normalizado = (columna: string) =>
  sql.raw(`translate(upper(${columna}), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN')`);

export function escaparLike(texto: string): string {
  return texto.replace(/[\\%_]/g, (c) => `\\${c}`);
}
