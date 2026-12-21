import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createDb } from '../../db/client.js';
import { latestSuccessfulRuns } from '../../db/import-runs.js';
import { importRuns } from '../../db/schema.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_test');
const { db, sql } = createDb(testUrl);

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_test with (force)');
  await admin.unsafe('create database mirador_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

afterAll(async () => {
  await sql.end();
});

describe('import_runs', () => {
  it('returns the newest successful run per source and ignores failed or running ones', async () => {
    await db.insert(importRuns).values([
      {
        sourceId: 'rues',
        status: 'ok',
        finishedAt: new Date('2026-11-27T05:00:00Z'),
        rowCount: 10,
      },
      {
        sourceId: 'rues',
        status: 'ok',
        finishedAt: new Date('2026-11-28T05:00:00Z'),
        rowCount: 12,
      },
      {
        sourceId: 'rues',
        status: 'failed',
        finishedAt: new Date('2026-11-29T05:00:00Z'),
        error: 'x',
      },
      { sourceId: 'invima', status: 'running' },
    ]);
    const runs = await latestSuccessfulRuns(db);
    expect([...runs.keys()]).toEqual(['rues']);
    expect(runs.get('rues')).toEqual({ finishedAt: new Date('2026-11-28T05:00:00Z'), rows: 12 });
  });

  it('rejects an unknown status', async () => {
    await expect(
      sql`insert into import_runs (source_id, status) values ('x', 'weird')`,
    ).rejects.toThrow(/import_runs_status_check/);
  });

  it('rolls every migration back cleanly, newest first', async () => {
    const { readFileSync } = await import('node:fs');
    for (const [file, table] of [
      ['0017_down.sql', 'reps_geocodificaciones'],
      ['0015_down.sql', 'zonas_wifi'],
      ['0014_down.sql', 'reps_sedes'],
      ['0013_down.sql', 'api_keys'],
      ['0012_down.sql', 'secop_contratos_plata_ciudad_idx'],
      ['0011_down.sql', 'secop_contratos_obras_id_idx'],
      ['0009_down.sql', 'sic_sanciones'],
      ['0008_down.sql', 'fogafin_entidades'],
      ['0007_down.sql', 'fogacoop_cooperativas'],
      ['0006_down.sql', 'supersolidaria_entidades'],
      ['0005_down.sql', 'rues_matriculas_nombre_prefix_idx'],
      ['0004_down.sql', 'import_checkpoints'],
      ['0003_down.sql', 'secop_contratos'],
      ['0002_down.sql', 'sipsa_prices'],
      ['0001_down.sql', 'market_prices'],
      ['0000_down.sql', 'import_runs'],
    ]) {
      await sql.unsafe(readFileSync(`drizzle/rollback/${file}`, 'utf8'));
      const [{ exists }] = await sql`select to_regclass(${table}) is not null as exists`;
      expect(exists).toBe(false);
    }
  });
});
