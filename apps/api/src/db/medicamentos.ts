import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type { FilaRegistro, MedicamentosDeps } from '../medicamentos/types.js';
import { CATALOG } from '../sources/catalog.js';

const FUENTE_INVIMA = 'invima-cum-i7cb-raxc';
const FUENTE_VENCIDOS = 'invima-cum-vencidos-vwwf-4ftk';

for (const fuente of [FUENTE_INVIMA, FUENTE_VENCIDOS]) {
  if (!CATALOG.some((s) => s.id === fuente)) throw new Error(`${fuente} source missing`);
}

type FilaSql = {
  registro: string;
  producto: string | null;
  titular: string | null;
  estadoregistro: string | null;
  vencimientos: string[] | null;
  principios: string[] | null;
  forma: string | null;
  via: string | null;
  presentaciones: string[] | null;
};

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const filas = await db.execute<{ finished_at: Date | null }>(sql`
    select max(finished_at) as finished_at from import_runs
    where source_id in (${FUENTE_INVIMA}, ${FUENTE_VENCIDOS}) and status = 'ok'
      and finished_at is not null
    having bool_or(source_id = ${FUENTE_INVIMA})
  `);
  return filas[0]?.finished_at ? new Date(filas[0].finished_at) : null;
}

async function filasPorRegistro(db: PostgresJsDatabase): Promise<FilaRegistro[]> {
  const filas = await db.execute<FilaSql>(sql`
    select
      registrosanitario as registro,
      min(producto) as producto,
      min(titular) as titular,
      min(estadoregistro) as estadoregistro,
      array_agg(distinct fechavencimiento) filter (where fechavencimiento is not null) as vencimientos,
      array_agg(distinct principioactivo) filter (where principioactivo is not null) as principios,
      mode() within group (order by formafarmaceutica) as forma,
      mode() within group (order by viaadministracion) as via,
      array_agg(distinct descripcioncomercial)
        filter (where estadocum = 'Activo' and descripcioncomercial is not null) as presentaciones
    from (
      select registrosanitario, producto, titular, estadoregistro, fechavencimiento, principioactivo,
        formafarmaceutica, viaadministracion, descripcioncomercial, estadocum
      from invima_cum
      union all
      select registrosanitario, producto, titular, estadoregistro, fechavencimiento, principioactivo,
        formafarmaceutica, viaadministracion, descripcioncomercial, estadocum
      from invima_cum_vencidos v
      where not exists (
        select 1 from invima_cum c where c.registrosanitario = v.registrosanitario
      )
    ) cum
    where registrosanitario is not null and btrim(registrosanitario) <> ''
    group by registrosanitario
  `);
  return filas.map((f) => ({
    ...f,
    vencimientos: f.vencimientos ?? [],
    principios: f.principios ?? [],
    presentaciones: f.presentaciones ?? [],
  }));
}

export function createMedicamentosDeps(db: PostgresJsDatabase): MedicamentosDeps {
  return {
    version: () => ultimaImportacion(db),
    filas: () => filasPorRegistro(db),
  };
}
