import { type SQL, sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type { ClinicasDeps, ConsultaClinicas, Corte, FilaClinica } from '../clinicas/types.js';
import { escaparLike, normalizado } from './secop-sql.js';

export const LIMITE_CLINICAS = 20;

const columnas = sql`
  codigohabilitacionsede, codigoprestador, nombreprestador, nombresede, numeroidentificacion,
  naturalezajuridica, ese, departamentodededesc, municipiosededesc, direcci_nsede, claseprestador,
  t_lefonosede, latitud, longitud
`;

const nombre = sql.raw(
  `to_tsvector('simple', regexp_replace(replace(translate(upper(coalesce(nombreprestador, '') || ' ' || coalesce(nombresede, '')), 'ÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÑÇÝàáâãäåèéêëìíîïòóôõöùúûüñçý', 'AAAAAAEEEEIIIIOOOOOUUUUNCYAAAAAAEEEEIIIIOOOOOUUUUNCY'), '.', ''), '[^A-Z0-9]+', ' ', 'g'))`,
);

async function ultimoCorte(db: PostgresJsDatabase): Promise<{ corte: string | null } | null> {
  const filas = await db.execute<{ fecha_corte_reps: string | null }>(sql`
    select fecha_corte_reps from reps_sedes order by source_updated_at desc nulls last limit 1
  `);
  return filas.length === 0 ? null : { corte: filas[0].fecha_corte_reps };
}

function filtro(consulta: ConsultaClinicas): SQL {
  if (consulta.tipo === 'numero') {
    return sql`(codigohabilitacionsede = ${consulta.numero} or codigoprestador = ${consulta.numero}
      or numeroidentificacion = ${consulta.nit})`;
  }
  const consultaTs = consulta.palabras.map((p) => `${p}:*`).join(' & ');
  return sql`${nombre} @@ to_tsquery('simple', ${consultaTs})`;
}

async function leer(
  db: PostgresJsDatabase,
  donde: SQL,
  municipio: string | null,
): Promise<Corte | null> {
  const ultimo = await ultimoCorte(db);
  if (!ultimo) return null;
  const prefijo = municipio === null ? null : `${escaparLike(municipio)}%`;
  const filas = await db.execute<FilaClinica>(sql`
    select ${columnas} from reps_sedes
    where ${donde}
      and fecha_corte_reps is not distinct from ${ultimo.corte}
      and (${prefijo}::text is null or ${normalizado('municipiosededesc')} like ${prefijo})
    order by nombreprestador, nombresede, codigohabilitacionsede
    limit ${LIMITE_CLINICAS}
  `);
  return { corte: ultimo.corte, filas: [...filas] };
}

export function createClinicasDeps(db: PostgresJsDatabase): ClinicasDeps {
  return {
    buscar: (consulta) => leer(db, filtro(consulta), consulta.municipio),
    sede: (id) => leer(db, sql`codigohabilitacionsede = ${id}`, null),
  };
}
