import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type { FilaParadero, ParaderosDeps } from '../paraderos/types.js';
import { CATALOG } from '../sources/catalog.js';

const FUENTES = ['transmilenio-estaciones-troncales', 'transmilenio-paraderos-zonales'] as const;

for (const id of FUENTES) {
  if (!CATALOG.some((s) => s.id === id)) throw new Error(`${id} missing from the catalog`);
}

type FilaSql = {
  codigo: string;
  nombre: string;
  direccion: string | null;
  latitud: number;
  longitud: number;
};

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const filas = await db.execute<{ fuente: string; finished_at: Date }>(sql`
    select distinct on (source_id) source_id as fuente, finished_at
    from import_runs
    where source_id in (${sql.join(
      FUENTES.map((f) => sql`${f}`),
      sql`, `,
    )})
      and status = 'ok' and finished_at is not null
    order by source_id, finished_at desc
  `);
  if (filas.length < FUENTES.length) return null;
  return new Date(Math.min(...filas.map((f) => new Date(f.finished_at).getTime())));
}

async function todas(db: PostgresJsDatabase): Promise<FilaParadero[]> {
  const [troncales, zonales] = await Promise.all([
    db.execute<FilaSql>(
      sql`select codigo, nombre, direccion, latitud, longitud from estaciones_troncales`,
    ),
    db.execute<FilaSql>(
      sql`select codigo, nombre, direccion, latitud, longitud from paraderos_zonales`,
    ),
  ]);
  return [
    ...troncales.map((f) => ({ ...f, tipo: 'troncal' as const })),
    ...zonales.map((f) => ({ ...f, tipo: 'zonal' as const })),
  ];
}

export function createParaderosDeps(db: PostgresJsDatabase): ParaderosDeps {
  return {
    version: () => ultimaImportacion(db),
    filas: () => todas(db),
  };
}
