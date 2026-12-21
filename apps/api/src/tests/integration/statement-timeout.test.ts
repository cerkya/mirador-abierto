import { describe, expect, it } from 'vitest';
import { createApiDb, createDb, STATEMENT_TIMEOUT_MS } from '../../db/client.js';
import { adminUrl } from './database-url.js';

describe('statement timeout', () => {
  it('is 10 seconds on the API connections', async () => {
    expect(STATEMENT_TIMEOUT_MS).toBe(10_000);
    const { sql } = createApiDb(adminUrl);
    try {
      const [fila] = await sql`show statement_timeout`;
      expect(fila?.statement_timeout).toBe('10s');
    } finally {
      await sql.end();
    }
  });

  it('cancels a query that runs past the limit with SQLSTATE 57014', async () => {
    const { sql } = createDb(adminUrl, { statementTimeoutMs: 200 });
    try {
      await expect(sql`select pg_sleep(3)`).rejects.toMatchObject({ code: '57014' });
      const [fila] = await sql`select 1 as uno`;
      expect(fila?.uno).toBe(1);
    } finally {
      await sql.end();
    }
  });

  it('leaves connections without the option unlimited, for migrations and admin tools', async () => {
    const { sql } = createDb(adminUrl);
    try {
      const [fila] = await sql`show statement_timeout`;
      expect(fila?.statement_timeout).toBe('0');
    } finally {
      await sql.end();
    }
  });
});
