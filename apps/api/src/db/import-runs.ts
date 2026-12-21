import { sql } from 'drizzle-orm';
import type { PostgresJsDatabase } from 'drizzle-orm/postgres-js';

export type LastRun = { finishedAt: Date; rows: number };

export async function latestSuccessfulRuns(db: PostgresJsDatabase): Promise<Map<string, LastRun>> {
  const rows = await db.execute<{ source_id: string; finished_at: Date; row_count: number }>(sql`
    select distinct on (source_id) source_id, finished_at, row_count
    from import_runs
    where status = 'ok'
    order by source_id, finished_at desc
  `);
  return new Map(
    rows.map((r) => [r.source_id, { finishedAt: new Date(r.finished_at), rows: r.row_count }]),
  );
}
