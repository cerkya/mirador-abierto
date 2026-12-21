import { gunzipSync } from 'node:zlib';
import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import type { CiclorrutasDeps } from '../ciclorrutas/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { conCiclorrutas, filaCiclorruta, IMPORTADO_CICLORRUTAS } from './ciclorrutas-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(ciclorrutas?: CiclorrutasDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
    ciclorrutas,
  });
}

async function pedir(app: ReturnType<typeof appWith>, headers: Record<string, string> = {}) {
  const res = await app.request('/v1/ciclorrutas', { headers });
  const crudo = Buffer.from(await res.arrayBuffer());
  const gzip = res.headers.get('content-encoding') === 'gzip';
  const texto = gzip ? gunzipSync(crudo).toString('utf8') : crudo.toString('utf8');
  return { res, json: texto ? JSON.parse(texto) : null };
}

const NORTE = filaCiclorruta('34008874', [
  [-74.09747, 4.68411],
  [-74.09745, 4.68414],
]);
const CENTRO = filaCiclorruta('34000461', [
  [-74.06, 4.61],
  [-74.05921, 4.61087],
  [-74.059, 4.612],
]);

describe('GET /v1/ciclorrutas', () => {
  it('answers the whole network as gzip JSON sorted by id, with generado', async () => {
    const { res, json } = await pedir(appWith(conCiclorrutas([NORTE, CENTRO])));
    expect(res.status).toBe(200);
    expect(res.headers.get('content-encoding')).toBe('gzip');
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(res.headers.get('cache-control')).toBe('public, max-age=3600');
    expect(res.headers.get('etag')).toMatch(/^W\/"[0-9a-f]{32}"$/);
    expect(json).toEqual({
      generado: IMPORTADO_CICLORRUTAS.toISOString(),
      ciclorrutas: [
        {
          id: '34000461',
          coordenadas: [
            [-74.06, 4.61],
            [-74.05921, 4.61087],
            [-74.059, 4.612],
          ],
        },
        {
          id: '34008874',
          coordenadas: [
            [-74.09747, 4.68411],
            [-74.09745, 4.68414],
          ],
        },
      ],
    });
  });

  it('answers 304 with no body when the phone already has the file', async () => {
    const app = appWith(conCiclorrutas([NORTE, CENTRO]));
    const { res } = await pedir(app);
    const etag = res.headers.get('etag') ?? '';
    const otra = await app.request('/v1/ciclorrutas', { headers: { 'If-None-Match': etag } });
    expect(otra.status).toBe(304);
    expect(otra.headers.get('etag')).toBe(etag);
    expect(await otra.text()).toBe('');
    const vieja = await pedir(app, { 'If-None-Match': 'W/"0000"' });
    expect(vieja.res.status).toBe(200);
  });

  it('keeps the same ETag when a new import brings the same lanes', async () => {
    let version = IMPORTADO_CICLORRUTAS;
    const deps: CiclorrutasDeps = { version: async () => version, filas: async () => [CENTRO] };
    const app = appWith(deps);
    const antes = (await pedir(app)).res.headers.get('etag');
    version = new Date('2026-12-15T07:00:00Z');
    const { res, json } = await pedir(app);
    expect(res.headers.get('etag')).toBe(antes);
    expect(json.generado).toBe('2026-12-15T07:00:00.000Z');
  });

  it('leaves out stored rows whose points are not a line', async () => {
    const malas = [
      filaCiclorruta('a', [[-74.06, 4.61]]),
      filaCiclorruta('b', [
        [-74.06, 4.61],
        ['x', 4.61],
      ]),
      filaCiclorruta('c', null),
      filaCiclorruta('d', [[-74.06], [-74.05, 4.61]]),
      filaCiclorruta('e', [
        [-74.06, 4.61],
        [-74.05, 91],
      ]),
    ];
    const { json } = await pedir(appWith(conCiclorrutas([...malas, CENTRO])));
    expect(json.ciclorrutas.map((l: { id: string }) => l.id)).toEqual(['34000461']);
  });

  it('answers 503 ciclorrutas_unavailable before the first import, on a database error and without lanes wired', async () => {
    const roto: CiclorrutasDeps = {
      version: async () => {
        throw new Error('db down');
      },
      filas: async () => [],
    };
    for (const app of [appWith(conCiclorrutas([CENTRO], null)), appWith(roto), appWith()]) {
      const { res, json } = await pedir(app);
      expect(res.status).toBe(503);
      expect(json).toEqual({ error: 'ciclorrutas_unavailable' });
    }
  });

  it('reads the stored lanes once per import, not once per request', async () => {
    let lecturas = 0;
    const deps: CiclorrutasDeps = {
      version: async () => IMPORTADO_CICLORRUTAS,
      filas: async () => {
        lecturas += 1;
        return [CENTRO];
      },
    };
    const app = appWith(deps);
    await Promise.all([pedir(app), pedir(app), pedir(app)]);
    expect(lecturas).toBe(1);
  });
});
