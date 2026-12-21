import { drizzle } from 'drizzle-orm/postgres-js';
import postgres from 'postgres';

export const STATEMENT_TIMEOUT_MS = 10_000;

export function createDb(
  url: string,
  { statementTimeoutMs }: { statementTimeoutMs?: number } = {},
) {
  const sql = postgres(url, {
    max: 5,
    idle_timeout: 20,
    ...(statementTimeoutMs === undefined
      ? {}
      : { connection: { statement_timeout: statementTimeoutMs } }),
  });
  return { db: drizzle(sql), sql };
}

export function createApiDb(url: string) {
  return createDb(url, { statementTimeoutMs: STATEMENT_TIMEOUT_MS });
}
