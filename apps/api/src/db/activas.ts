import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';
import type { ActivasDeps } from '../activas/types.js';

export function createActivasDeps(db: PostgresJsDatabase): ActivasDeps {
  return {
    async contar(mes) {
      await db.execute(sql`
        insert into instalaciones_activas_mes (mes, total)
        values (${mes}, 1)
        on conflict (mes) do update set total = instalaciones_activas_mes.total + 1
      `);
    },
  };
}
