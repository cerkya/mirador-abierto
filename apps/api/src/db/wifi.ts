import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import { PUBLICADORES_WIFI } from '../wifi/fuentes.js';
import type { FilaWifi, WifiDeps } from '../wifi/types.js';

const FUENTES = sql.join(
  [...PUBLICADORES_WIFI.keys()].map((id) => sql`${id}`),
  sql`, `,
);

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const [fila] = await db.execute<{ finished_at: Date }>(sql`
    select finished_at from import_runs
    where source_id in (${FUENTES}) and status = 'ok' and finished_at is not null
    order by finished_at desc
    limit 1
  `);
  return fila ? new Date(fila.finished_at) : null;
}

export function createWifiDeps(db: PostgresJsDatabase): WifiDeps {
  return {
    version: () => ultimaImportacion(db),
    filas: async () => [
      ...(await db.execute<FilaWifi>(
        sql`select codigo, nombre, direccion, latitud, longitud, fuente from zonas_wifi
             where fuente in (${FUENTES})`,
      )),
    ],
  };
}
