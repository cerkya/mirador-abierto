import { createHash } from 'node:crypto';
import { existsSync, readFileSync, realpathSync } from 'node:fs';
import { createServer } from 'node:net';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const COMPOSE_DEFAULT_PORT = '5433';

export const repoRoot = resolve(fileURLToPath(new URL('..', import.meta.url)));

export function configuredPort(root = repoRoot, env = process.env) {
  if (env.MIRADOR_DB_PORT) return env.MIRADOR_DB_PORT;
  const file = join(root, '.env');
  if (!existsSync(file)) return null;
  const line = readFileSync(file, 'utf8').match(/^\s*MIRADOR_DB_PORT\s*=\s*["']?(\d+)["']?\s*$/m);
  return line ? line[1] : null;
}

export function composeProject(root = repoRoot) {
  const real = realpathSync(root);
  const name = basename(real)
    .toLowerCase()
    .replace(/[^a-z0-9_-]+/g, '-');
  const hash = createHash('sha256').update(real).digest('hex').slice(0, 8);
  return `mirador-${name}-${hash}`;
}

export const adminUrl = (port) => `postgres://mirador@127.0.0.1:${port}/postgres`;

export function testDatabaseUrl(root = repoRoot, env = process.env) {
  return env.TEST_DATABASE_URL ?? adminUrl(configuredPort(root, env) ?? COMPOSE_DEFAULT_PORT);
}

function listenOn(port) {
  return new Promise((ok) => {
    const server = createServer();
    server.once('error', () => ok(null));
    server.listen(Number(port), '127.0.0.1', () => {
      const bound = String(server.address().port);
      server.close(() => ok(bound));
    });
  });
}

export async function withDbEnv(root = repoRoot, env = process.env, log = console.error) {
  const configured = configuredPort(root, env);
  let port = configured && (await listenOn(configured));
  if (configured && !port)
    log(`with-db: port ${configured} is busy (a database already running?); using a free port`);
  port ||= await listenOn(0);
  return {
    MIRADOR_DB_PORT: port,
    COMPOSE_PROJECT_NAME: composeProject(root),
    TEST_DATABASE_URL: adminUrl(port),
  };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const vars = await withDbEnv(process.argv[2] ?? repoRoot);
  for (const [k, v] of Object.entries(vars)) console.log(`export ${k}='${v}'`);
}
