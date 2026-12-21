import { serve } from '@hono/node-server';
import { createApp } from './app.js';
import { leerEntero, versionDe } from './config.js';

const env = process.env;
const app = createApp({
  baseUrl: env.MIRADOR_API_URL ?? 'https://api-mirador.cerkya.com',
  timeoutMs: leerEntero(env, 'UPSTREAM_TIMEOUT_MS', 8000),
  limitePorMinuto: leerEntero(env, 'RATE_LIMIT_PER_MINUTE', 60),
  version: versionDe(env),
  tokenApi: env.MIRADOR_API_TOKEN || undefined,
});
const port = leerEntero(env, 'PORT', 3000);
serve({ fetch: app.fetch, port });
console.log(`mirador mcp on :${port}`);
