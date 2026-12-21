import { existsSync } from 'node:fs';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import { createDb } from './client.js';

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is not set');
  process.exit(1);
}
if (!existsSync('drizzle/meta/_journal.json')) {
  console.log('no migrations yet');
  process.exit(0);
}
const { db, sql } = createDb(url);
await migrate(db, { migrationsFolder: 'drizzle' });
await sql.end();
