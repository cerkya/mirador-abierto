import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type {
  ConsultaPlata,
  DatosPlata,
  GrupoCrudo,
  MayorCrudo,
  PlataDeps,
} from '../plata/types.js';
import { CATALOG } from '../sources/catalog.js';
import { escaparLike, normalizado } from './secop-sql.js';

const FUENTE_SECOP = 'secop-ii-jbjy-vk9h';

if (!CATALOG.some((s) => s.id === FUENTE_SECOP)) throw new Error('SECOP II source missing');

export const MAX_TIPOS = 6;
export const MAX_ENTIDADES = 5;
export const MAX_MAYORES = 5;
export const MAX_OTRAS = 5;

const VALOR_VALIDO = sql.raw(String.raw`valor_del_contrato ~ '^\d+(\.\d+)?$'`);
const VALOR = sql`(case when ${VALOR_VALIDO} then valor_del_contrato::numeric end)`;

type Municipio = {
  clave: string;
  nombre: string;
  departamento: string | null;
  contratos: number;
};

const ciudadNorm = normalizado('ciudad');

function ventana({ anio }: ConsultaPlata) {
  return sql`orden = 'Territorial'
    and fecha_de_firma >= ${`${anio}-01-01`} and fecha_de_firma < ${`${anio + 1}-01-01`}`;
}

async function municipios(db: PostgresJsDatabase, consulta: ConsultaPlata): Promise<Municipio[]> {
  const prefijo = `${escaparLike(consulta.ciudad)}%`;
  return db.execute<Municipio>(sql`
    select ${ciudadNorm} as clave,
      mode() within group (order by ciudad) as nombre,
      mode() within group (order by departamento) as departamento,
      count(*)::int as contratos
    from secop_contratos
    where ${ventana(consulta)}
      and ${ciudadNorm} like ${prefijo}
      and ${ciudadNorm} <> 'NO DEFINIDO'
    group by ${ciudadNorm}
    order by contratos desc, clave
  `);
}

async function grupos(
  db: PostgresJsDatabase,
  consulta: ConsultaPlata,
  clave: string,
  columna: 'tipo_de_contrato' | 'nombre_entidad',
  limite: number,
): Promise<GrupoCrudo[]> {
  const col = sql.raw(columna);
  return db.execute<GrupoCrudo>(sql`
    select ${col} as nombre, sum(${VALOR})::text as total, count(*)::int as contratos
    from secop_contratos
    where ${ventana(consulta)} and ${ciudadNorm} = ${clave}
    group by ${col}
    order by sum(${VALOR}) desc nulls last, count(*) desc, ${col}
    limit ${limite}
  `);
}

async function mayores(
  db: PostgresJsDatabase,
  consulta: ConsultaPlata,
  clave: string,
): Promise<MayorCrudo[]> {
  return db.execute<MayorCrudo>(sql`
    select id_contrato, objeto_del_contrato, descripcion_del_proceso, nombre_entidad,
      proveedor_adjudicado, valor_del_contrato, fecha_de_firma, urlproceso
    from secop_contratos
    where ${ventana(consulta)} and ${ciudadNorm} = ${clave}
      and ${VALOR_VALIDO}
      and id_contrato is not null
      and coalesce(nullif(btrim(objeto_del_contrato), ''), nullif(btrim(descripcion_del_proceso), ''))
        is not null
    order by ${VALOR} desc, id_contrato
    limit ${MAX_MAYORES}
  `);
}

async function total(
  db: PostgresJsDatabase,
  consulta: ConsultaPlata,
  clave: string,
): Promise<string | null> {
  const [fila] = await db.execute<{ total: string | null }>(sql`
    select sum(${VALOR})::text as total
    from secop_contratos
    where ${ventana(consulta)} and ${ciudadNorm} = ${clave}
  `);
  return fila?.total ?? null;
}

async function resumir(
  db: PostgresJsDatabase,
  consulta: ConsultaPlata,
): Promise<DatosPlata | null> {
  const todos = await municipios(db, consulta);
  const elegido = todos.find((m) => m.clave === consulta.ciudad) ?? todos[0];
  if (!elegido) return null;
  const [suma, porTipo, porEntidad, grandes] = await Promise.all([
    total(db, consulta, elegido.clave),
    grupos(db, consulta, elegido.clave, 'tipo_de_contrato', MAX_TIPOS),
    grupos(db, consulta, elegido.clave, 'nombre_entidad', MAX_ENTIDADES),
    mayores(db, consulta, elegido.clave),
  ]);
  return {
    ciudad: elegido.nombre,
    departamento: elegido.departamento,
    contratos: elegido.contratos,
    total: suma,
    porTipo,
    porEntidad,
    mayores: grandes,
    otras: todos
      .filter((m) => m !== elegido)
      .slice(0, MAX_OTRAS)
      .map((m) => m.nombre),
  };
}

async function ultimaImportacion(db: PostgresJsDatabase): Promise<Date | null> {
  const filas = await db.execute<{ finished_at: Date }>(sql`
    select finished_at from import_runs
    where source_id = ${FUENTE_SECOP} and status = 'ok' and finished_at is not null
    order by finished_at desc
    limit 1
  `);
  return filas[0] ? new Date(filas[0].finished_at) : null;
}

export function createPlataDeps(db: PostgresJsDatabase): PlataDeps {
  return { resumir: (consulta) => resumir(db, consulta), version: () => ultimaImportacion(db) };
}
