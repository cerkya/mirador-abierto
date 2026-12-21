import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { versionDe } from '../version.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

describe('versionDe', () => {
  it('prefers APP_VERSION, then the commit variables, then dev', () => {
    expect(versionDe({ APP_VERSION: 'v1', SOURCE_COMMIT: 'abc' })).toBe('v1');
    expect(versionDe({ SOURCE_COMMIT: 'abc123' })).toBe('abc123');
    expect(versionDe({ GIT_COMMIT_SHA: 'def456' })).toBe('def456');
    expect(versionDe({ APP_VERSION: '', SOURCE_COMMIT: ' ', GIT_COMMIT_SHA: 'def456' })).toBe(
      'def456',
    );
    expect(versionDe({})).toBe('dev');
    expect(versionDe({ APP_VERSION: '  ' })).toBe('dev');
  });

  it('shows up in /healthz and /v1', async () => {
    const app = createApp({
      version: versionDe({ SOURCE_COMMIT: '0123abc' }),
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
    });
    expect(await (await app.request('/healthz')).json()).toMatchObject({ version: '0123abc' });
    expect(await (await app.request('/v1')).json()).toEqual({
      name: 'mirador',
      version: '0123abc',
    });
  });
});
