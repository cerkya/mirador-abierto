import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import { FUENTE_LUGARES } from '../lugares/catalogo.js';
import type { FilaLugar, LugaresDeps } from '../lugares/types.js';

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const [fila] = await db.execute<{ finished_at: Date }>(sql`
    select finished_at from import_runs
    where source_id = ${FUENTE_LUGARES} and status = 'ok' and finished_at is not null
    order by finished_at desc
    limit 1
  `);
  return fila ? new Date(fila.finished_at) : null;
}

export function createLugaresDeps(db: PostgresJsDatabase): LugaresDeps {
  return {
    version: () => ultimaImportacion(db),
    filas: async () => [
      ...(await db.execute<FilaLugar>(
        sql`select codigo, nombre, tipo, latitud, longitud, radio, alias from lugares`,
      )),
    ],
  };
}
