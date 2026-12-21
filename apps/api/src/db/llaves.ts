import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import { CUOTA_DIARIA_PREDETERMINADA, POR_MINUTO_PREDETERMINADO } from '../llaves/limites.js';
import { generarLlave } from '../llaves/llave.js';
import type { LlaveGuardada, LlavesDeps } from '../llaves/types.js';

type FilaLlave = {
  id: number;
  secret_hash: Buffer;
  per_minute: number;
  daily_quota: number;
  revoked: boolean;
};

export function createLlavesDeps(db: PostgresJsDatabase): LlavesDeps {
  return {
    async buscar(hash): Promise<LlaveGuardada | null> {
      const [fila] = await db.execute<FilaLlave>(sql`
        select id, secret_hash, per_minute, daily_quota, revoked_at is not null as revoked
        from api_keys where secret_hash = ${hash}
      `);
      if (!fila) return null;
      return {
        id: fila.id,
        hash: Buffer.from(fila.secret_hash),
        porMinuto: fila.per_minute,
        cuotaDiaria: fila.daily_quota,
        revocada: fila.revoked,
      };
    },
    async contarDia(id, dia, cuota) {
      const filas = await db.execute(sql`
        insert into api_key_days (key_id, day, requests)
        select ${id}, ${dia}::date, 1 where ${cuota} > 0
        on conflict (key_id, day) do update set requests = api_key_days.requests + 1
        where api_key_days.requests < ${cuota}
        returning requests
      `);
      return filas.length === 1;
    },
    async registrarUso(id, dia, ruta) {
      await db.execute(sql`
        insert into api_key_usage (key_id, day, endpoint, requests)
        values (${id}, ${dia}::date, ${ruta}, 1)
        on conflict (key_id, day, endpoint) do update set requests = api_key_usage.requests + 1
      `);
    },
  };
}

export type NuevaLlave = {
  proyecto: string;
  correo: string;
  porMinuto?: number;
  cuotaDiaria?: number;
};

/** Creates a key and returns its secret. The secret is not stored and cannot be shown again. */
export async function crearLlave(db: PostgresJsDatabase, nueva: NuevaLlave) {
  const { llave, prefijo, hash } = generarLlave();
  const [fila] = await db.execute<{ id: number }>(sql`
    insert into api_keys (prefix, secret_hash, project, contact_email, per_minute, daily_quota)
    values (${prefijo}, ${hash}, ${nueva.proyecto}, ${nueva.correo},
      ${nueva.porMinuto ?? POR_MINUTO_PREDETERMINADO},
      ${nueva.cuotaDiaria ?? CUOTA_DIARIA_PREDETERMINADA})
    returning id
  `);
  if (!fila) throw new Error('api key insert returned no row');
  return { id: fila.id, llave, prefijo };
}

/** Revokes a key. Answers false when the key does not exist or was already revoked. */
export async function revocarLlave(db: PostgresJsDatabase, id: number): Promise<boolean> {
  const filas = await db.execute(sql`
    update api_keys set revoked_at = now() where id = ${id} and revoked_at is null returning id
  `);
  return filas.length === 1;
}

export type UsoDiario = {
  dia: string;
  id: number;
  prefijo: string;
  proyecto: string;
  ruta: string;
  peticiones: number;
};

/** Requests per key, route and UTC day between two days, both included. */
export async function usoPorDia(
  db: PostgresJsDatabase,
  { desde, hasta }: { desde: string; hasta: string },
): Promise<UsoDiario[]> {
  const filas = await db.execute<UsoDiario>(sql`
    select to_char(u.day, 'YYYY-MM-DD') as dia, k.id, k.prefix as prefijo, k.project as proyecto,
      u.endpoint as ruta, u.requests as peticiones
    from api_key_usage u join api_keys k on k.id = u.key_id
    where u.day between ${desde}::date and ${hasta}::date
    order by u.day, k.id, u.endpoint
  `);
  return [...filas];
}
