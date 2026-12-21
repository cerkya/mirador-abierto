import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import { normalizarNombre, sinAcentos } from '../empresas/nombre.js';
import type { BusquedaEmpresa, Empresa, EmpresasDeps, FichaEmpresa } from '../empresas/types.js';

type FilaRues = {
  nit: string;
  digito_verificacion: string | null;
  razon_social: string | null;
  camara_comercio: string | null;
  fecha_matricula: string | null;
  estado_matricula: string | null;
  ultimo_ano_renovado: string | null;
};

const LIMITE = 10;
const CANDIDATAS = 2000;
const AHORRO_Y_CREDITO = 'AHORRO Y CREDITO';
const ANIO = /^(19|20)\d{2}$/;
const FECHA_COMPACTA = /^(\d{4})(\d{2})(\d{2})$/;

const nombreNormalizado = (columna: string) =>
  sql.raw(`translate(upper(${columna}), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN')`);

const prioridad = sql`
  (upper(categoria_matricula) like '%PRINCIPAL%') desc,
  (estado_matricula = 'ACTIVA') desc,
  (case when ultimo_ano_renovado ~ '^(19|20)[0-9]{2}$' then ultimo_ano_renovado::int end) desc nulls last
`;

const columnas = sql`
  nit, digito_verificacion, razon_social, camara_comercio, fecha_matricula,
  estado_matricula, ultimo_ano_renovado, categoria_matricula
`;

function fecha(valor: string | null): string | null {
  if (!valor) return null;
  const compacta = FECHA_COMPACTA.exec(valor);
  return compacta ? `${compacta[1]}-${compacta[2]}-${compacta[3]}` : valor;
}

function limpio(valor: string | null): string | null {
  const texto = valor?.trim();
  return texto ? texto : null;
}

function aEmpresa(fila: FilaRues): Empresa {
  return {
    nit: fila.nit,
    dv: limpio(fila.digito_verificacion),
    nombre: (fila.razon_social ?? '').replace(/\s+/g, ' ').trim(),
    ciudad: limpio(fila.camara_comercio),
    desde: fecha(limpio(fila.fecha_matricula)),
    estado: limpio(fila.estado_matricula),
    renovado:
      fila.ultimo_ano_renovado && ANIO.test(fila.ultimo_ano_renovado)
        ? fila.ultimo_ano_renovado
        : null,
  };
}

function escaparLike(texto: string): string {
  return texto.replace(/[\\%_]/g, (c) => `\\${c}`);
}

async function buscarPorNit(db: PostgresJsDatabase, nit: string): Promise<Empresa[]> {
  const filas = await db.execute<FilaRues>(sql`
    select ${columnas} from rues_matriculas
    where nit = ${nit}
    order by ${prioridad}
    limit 1
  `);
  return filas.map(aEmpresa);
}

async function buscarPorNombre(db: PostgresJsDatabase, prefijo: string): Promise<Empresa[]> {
  const patron = `${escaparLike(prefijo)}%`;
  const filas = await db.execute<FilaRues>(sql`
    select * from (
      select distinct on (nit) ${columnas}
      from (
        select ${columnas} from rues_matriculas
        where clase_identificacion = 'NIT'
          and nit <> ''
          and ${nombreNormalizado('razon_social')} like ${patron}
        limit ${CANDIDATAS}
      ) candidatas
      order by nit, ${prioridad}
    ) unicas
    order by (estado_matricula = 'ACTIVA') desc, razon_social
    limit ${LIMITE}
  `);
  return filas.map(aEmpresa);
}

type TablaMultas = { tabla: string; nombre: string; fecha: string };

const MULTAS_SECOP: TablaMultas = {
  tabla: 'secop_multas',
  nombre: 'nombre_proveedor_objeto_de',
  fecha: 'fecha_evento',
};
const MULTAS_SIC: TablaMultas = {
  tabla: 'sic_sanciones',
  nombre: 'multado',
  fecha: 'fecha_emitida',
};

async function fichaPorNit(db: PostgresJsDatabase, nit: string): Promise<FichaEmpresa> {
  const [rues] = await buscarPorNit(db, nit);
  const sfcFilas = await db.execute<{ razon_social: string | null; ciudad: string | null }>(sql`
    select razon_social, ciudad from superfinanciera_entidades
    where numeroidentificacion = ${nit}
    limit 1
  `);
  const sfcFila = sfcFilas[0];
  const sfc = sfcFila
    ? {
        nombre: (sfcFila.razon_social ?? '').replace(/\s+/g, ' ').trim(),
        ciudad: limpio(sfcFila.ciudad),
      }
    : null;
  const nombre = rues?.nombre || sfc?.nombre || '';
  const [supersolidaria, seguro, multas, sic] = await Promise.all([
    supersolidariaDe(db, nit),
    seguroDe(db, nit),
    multasDe(db, MULTAS_SECOP, nombre),
    multasDe(db, MULTAS_SIC, nombre),
  ]);
  return { rues: rues ?? null, sfc, supersolidaria, seguro, multas, sic };
}

async function supersolidariaDe(
  db: PostgresJsDatabase,
  nit: string,
): Promise<FichaEmpresa['supersolidaria']> {
  const filas = await db.execute<{ nombretipo: string | null }>(sql`
    select nombretipo from supersolidaria_entidades
    where nit = ${nit}
    order by fechaultirepo desc
    limit 1
  `);
  const fila = filas[0];
  if (!fila) return null;
  return { ahorro: sinAcentos(fila.nombretipo ?? '').includes(AHORRO_Y_CREDITO) };
}

async function seguroDe(db: PostgresJsDatabase, nit: string): Promise<boolean> {
  const filas = await db.execute<{ asegurada: boolean }>(sql`
    select (
      exists (select 1 from fogacoop_cooperativas where nit = ${nit})
      or exists (
        select 1 from superfinanciera_entidades s
        join fogafin_entidades f
          on f.codigo_tipo_entidad_de_la = s.tipo_entidad
         and f.codigo_entidad_de_la = s.cod_entidad
        where s.numeroidentificacion = ${nit}
      )
    ) as asegurada
  `);
  return filas[0]?.asegurada === true;
}

async function multasDe(
  db: PostgresJsDatabase,
  t: TablaMultas,
  nombre: string,
): Promise<FichaEmpresa['multas']> {
  const objetivo = normalizarNombre(nombre);
  const primera = objetivo.split(' ')[0];
  if (!primera) return { total: 0, ultima: null };
  const filas = await db.execute<{ proveedor: string | null; fecha: string | null }>(sql`
    select ${sql.raw(t.nombre)} as proveedor, ${sql.raw(t.fecha)} as fecha
    from ${sql.raw(t.tabla)}
    where ${nombreNormalizado(t.nombre)} like ${`${escaparLike(primera)}%`}
  `);
  const propias = filas.filter((f) => normalizarNombre(f.proveedor ?? '') === objetivo);
  const fechas = propias
    .map((f) => f.fecha?.slice(0, 10))
    .filter((f): f is string => Boolean(f))
    .sort();
  return { total: propias.length, ultima: fechas.at(-1) ?? null };
}

export function createEmpresasDeps(db: PostgresJsDatabase): EmpresasDeps {
  return {
    buscar: (q: BusquedaEmpresa) =>
      q.tipo === 'nit' ? buscarPorNit(db, q.nit) : buscarPorNombre(db, q.prefijo),
    ficha: (nit) => fichaPorNit(db, nit),
  };
}
