import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import { FUENTE_CICLORRUTAS } from '../ciclorrutas/red.js';
import type { CiclorrutasDeps, FilaCiclorruta } from '../ciclorrutas/types.js';

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const [fila] = await db.execute<{ finished_at: Date }>(sql`
    select finished_at from import_runs
    where source_id = ${FUENTE_CICLORRUTAS} and status = 'ok' and finished_at is not null
    order by finished_at desc
    limit 1
  `);
  return fila ? new Date(fila.finished_at) : null;
}

export function createCiclorrutasDeps(db: PostgresJsDatabase): CiclorrutasDeps {
  return {
    version: () => ultimaImportacion(db),
    filas: async () => [
      ...(await db.execute<FilaCiclorruta>(sql`select codigo, coordenadas from ciclorrutas`)),
    ],
  };
}
