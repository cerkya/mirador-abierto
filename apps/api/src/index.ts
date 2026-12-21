import { serve } from '@hono/node-server';
import { createApp } from './app.js';
import { createActivasDeps } from './db/activas.js';
import { createCiclorrutasDeps } from './db/ciclorrutas.js';
import { createApiDb } from './db/client.js';
import { createClinicasDeps } from './db/clinicas.js';
import { createEmpresasDeps } from './db/empresas.js';
import { latestSuccessfulRuns } from './db/import-runs.js';
import { createLlavesDeps } from './db/llaves.js';
import { createLugaresDeps } from './db/lugares.js';
import { createMedicamentosDeps } from './db/medicamentos.js';
import { createObrasDeps } from './db/obras.js';
import { createParaderosDeps } from './db/paraderos.js';
import { createPlataDeps } from './db/plata.js';
import { createPreciosDeps } from './db/precios.js';
import { createWifiDeps } from './db/wifi.js';
import { leerTokenInterno } from './llaves/interno.js';
import { createOtpClient } from './otp/client.js';
import { versionDe } from './version.js';
import { webConfigDe } from './web/config.js';

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is not set');
  process.exit(1);
}
const RMCAB_ESTACIONES = 'https://rmcab.ambientebogota.gov.co/ajax/getAllStations/';
const SUPERFINANCIERA_TRM =
  'https://www.datos.gov.co/resource/32sa-8pi3.json?$order=vigenciadesde%20DESC&$limit=1';
const SUPERFINANCIERA_TASAS =
  'https://www.datos.gov.co/resource/pare-7x5i.json?$order=vigencia_desde%20DESC&$limit=200';

async function leerJson(url: string, nombre: string) {
  const res = await fetch(url, {
    headers: { 'User-Agent': 'Mirador/0.1 (+https://cerkya.com)' },
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok) throw new Error(`${nombre} answered ${res.status}`);
  return JSON.parse(await res.text());
}
const { db, sql } = createApiDb(url);
const app = createApp({
  version: versionDe(process.env),
  checkDb: async () => {
    await sql`select 1`;
    return true;
  },
  latestRuns: () => latestSuccessfulRuns(db),
  aire: { descargar: () => leerJson(RMCAB_ESTACIONES, 'RMCAB') },
  dinero: {
    trm: () => leerJson(SUPERFINANCIERA_TRM, 'Superfinanciera TRM'),
    tasas: () => leerJson(SUPERFINANCIERA_TASAS, 'Superfinanciera tasas'),
  },
  clinicas: createClinicasDeps(db),
  empresas: createEmpresasDeps(db),
  medicamentos: createMedicamentosDeps(db),
  obras: createObrasDeps(db),
  paraderos: createParaderosDeps(db),
  otp: process.env.OTP_BASE_URL
    ? createOtpClient({ baseUrl: process.env.OTP_BASE_URL })
    : undefined,
  plata: createPlataDeps(db),
  precios: createPreciosDeps(db),
  web: webConfigDe(process.env),
  wifi: createWifiDeps(db),
  lugares: createLugaresDeps(db),
  ciclorrutas: createCiclorrutasDeps(db),
  activas: createActivasDeps(db),
  llaves: createLlavesDeps(db),
  tokenInterno: leerTokenInterno(process.env),
  contactoDesarrolladores: process.env.DEVELOPER_CONTACT_EMAIL || undefined,
});
const port = Number(process.env.PORT ?? 3000);
serve({ fetch: app.fetch, port });
console.log(`mirador api on :${port}`);
