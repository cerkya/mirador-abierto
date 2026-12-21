import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type { ConsultaObras, FilaObra, ObrasDeps } from '../obras/types.js';
import { escaparLike, normalizado } from './secop-sql.js';

export const LIMITE_OBRAS = 50;

const columnas = sql`
  id_contrato, objeto_del_contrato, descripcion_del_proceso, nombre_entidad, ciudad,
  departamento, estado_contrato, valor_del_contrato, valor_pagado,
  fecha_de_inicio_del_contrato, fecha_de_fin_del_contrato, proveedor_adjudicado,
  urlproceso, source_updated_at
`;

async function buscar(db: PostgresJsDatabase, consulta: ConsultaObras): Promise<FilaObra[]> {
  if (consulta.tipo === 'ids') {
    return db.execute<FilaObra>(sql`
      select ${columnas} from secop_contratos
      where tipo_de_contrato = 'Obra'
        and id_contrato in (${sql.join(
          consulta.ids.map((id) => sql`${id}`),
          sql`, `,
        )})
      order by id_contrato
    `);
  }
  const ciudad = `${escaparLike(consulta.ciudad)}%`;
  const texto = consulta.texto === null ? null : `%${escaparLike(consulta.texto)}%`;
  return db.execute<FilaObra>(sql`
    select ${columnas} from secop_contratos
    where tipo_de_contrato = 'Obra'
      and ${normalizado('ciudad')} like ${ciudad}
      and (${texto}::text is null
        or ${normalizado("coalesce(objeto_del_contrato, descripcion_del_proceso, '')")} like ${texto})
    order by fecha_de_inicio_del_contrato desc nulls last, id_contrato
    limit ${LIMITE_OBRAS}
  `);
}

export function createObrasDeps(db: PostgresJsDatabase): ObrasDeps {
  return { buscar: (consulta) => buscar(db, consulta) };
}
