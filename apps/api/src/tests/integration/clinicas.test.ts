import { readFileSync } from 'node:fs';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createClinicasDeps, LIMITE_CLINICAS } from '../../db/clinicas.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_clinicas_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
  version: 't',
  checkDb: async () => true,
  latestRuns: async () => new Map(),
  aire: sinAire,
  clinicas: createClinicasDeps(db),
  empresas: sinEmpresas,
  medicamentos: sinMedicamentos,
  obras: sinObras,
  paraderos: sinParaderos,
  plata: sinPlata,
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
});

const CORTE = 'Fecha corte REPS: Mar 12 2026  3:11PM';

type Sede = {
  codigo: string;
  prestador?: string;
  sede?: string;
  nit?: string | null;
  municipio?: string;
  corte?: string;
  actualizado?: string;
};

async function sede({
  codigo,
  prestador = 'CLINICA DEL SOL',
  sede: nombreSede = 'SEDE PRINCIPAL',
  nit = '900123456',
  municipio = 'LETICIA',
  corte = CORTE,
  actualizado = '2026-04-17T19:56:17Z',
}: Sede) {
  await sql`
    insert into reps_sedes (socrata_id, source_updated_at, codigohabilitacionsede,
      codigoprestador, nombreprestador, nombresede, numeroidentificacion, municipiosededesc,
      departamentodededesc, claseprestador, fecha_corte_reps)
    values (${`row-${codigo}-${corte}`}, ${actualizado}, ${codigo}, ${codigo.slice(0, 10)},
      ${prestador}, ${nombreSede}, ${nit}, ${municipio}, 'Amazonas',
      'Instituciones Prestadoras de Servicios de Salud - IPS', ${corte})`;
}

async function buscar(path: string): Promise<{ fechaCorte: string | null; ids: string[] }> {
  const res = await app.request(path);
  expect(res.status).toBe(200);
  const body = (await res.json()) as { fechaCorte: string | null; resultados: { id: string }[] };
  return { fechaCorte: body.fechaCorte, ids: body.resultados.map((c) => c.id) };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_clinicas_test with (force)');
  await admin.unsafe('create database mirador_clinicas_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from reps_sedes`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/clinicas with Postgres', () => {
  it('serves the phone and the pin of a company site as plain numbers', async () => {
    await sede({ codigo: '110010000101', prestador: 'CLINICA DEL COUNTRY', municipio: 'BOGOTÁ' });
    await sql`update reps_sedes set t_lefonosede = '6016911477', latitud = 4.6686,
      longitud = -74.0565 where codigohabilitacionsede = '110010000101'`;
    const res = await app.request('/v1/clinicas/110010000101');
    expect((await res.json()).clinica).toMatchObject({
      telefono: '6016911477',
      latitud: 4.6686,
      longitud: -74.0565,
    });
  });

  it('refuses a pin without its other coordinate', async () => {
    await sede({ codigo: '110010000101' });
    await expect(
      sql`update reps_sedes set latitud = 4.6 where codigohabilitacionsede = '110010000101'`,
    ).rejects.toThrow(/reps_sedes_coordenadas_check/);
  });

  it('answers 503 clinicas_unavailable while the table is empty', async () => {
    const res = await app.request('/v1/clinicas?q=clinica');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'clinicas_unavailable' });
    const una = await app.request('/v1/clinicas/910010001901');
    expect(una.status).toBe(503);
  });

  it('finds sites by any words of the provider or site name, accents and case aside', async () => {
    await sede({ codigo: '910010001901', prestador: 'E.S.E. Hospital San Rafael' });
    await sede({ codigo: '910010001902', prestador: 'CLÍNICA SANTA ANA', sede: 'Urgencias' });
    await sede({ codigo: '910010001903', prestador: 'RAFAEL PEREZ', sede: 'Consultorio' });
    expect(await buscar('/v1/clinicas?q=rafael%20hospital')).toEqual({
      fechaCorte: '2026-03-12',
      ids: ['910010001901'],
    });
    expect((await buscar('/v1/clinicas?q=clinica%20urgen')).ids).toEqual(['910010001902']);
    expect((await buscar('/v1/clinicas?q=Rafa')).ids).toEqual(['910010001901', '910010001903']);
    expect((await buscar('/v1/clinicas?q=nadie%20aqui')).ids).toEqual([]);
  });

  it('finds a name with dotted initials or other punctuation as it is written or without dots', async () => {
    await sede({ codigo: '910010001901', prestador: 'E.S.E. HOSPITAL SAN RAFAEL' });
    await sede({
      codigo: '910010001902',
      prestador: 'VIRREY SOLIS I.P.S. S.A.',
      sede: 'IPS/NORTE',
    });
    expect((await buscar('/v1/clinicas?q=E.S.E.%20Hospital')).ids).toEqual(['910010001901']);
    expect((await buscar('/v1/clinicas?q=ese%20hospital')).ids).toEqual(['910010001901']);
    expect((await buscar('/v1/clinicas?q=virrey%20I.P.S.%20S.A.')).ids).toEqual(['910010001902']);
    expect((await buscar('/v1/clinicas?q=ips%20norte')).ids).toEqual(['910010001902']);
  });

  it('finds names written with any accent, grave or acute', async () => {
    await sede({ codigo: '910010001901', prestador: 'Francisco Cèsar Muñoz Rodrìguez' });
    await sede({ codigo: '910010001902', prestador: 'CLÍNICA SÃO PAULO', sede: 'Unidad Ç' });
    expect((await buscar('/v1/clinicas?q=cesar%20munoz%20rodriguez')).ids).toEqual([
      '910010001901',
    ]);
    expect((await buscar('/v1/clinicas?q=C%C3%A8sar%20Rodr%C3%ACguez')).ids).toEqual([
      '910010001901',
    ]);
    expect((await buscar('/v1/clinicas?q=clinica%20sao%20paulo')).ids).toEqual(['910010001902']);
  });

  it('treats LIKE wildcards in the town as plain text', async () => {
    await sede({ codigo: '910010001901', municipio: 'BOGOTÁ' });
    await sede({ codigo: '910010001902', municipio: 'MEDELLÍN' });
    expect((await buscar('/v1/clinicas?q=clinica&municipio=bogota')).ids).toEqual(['910010001901']);
    expect((await buscar('/v1/clinicas?q=clinica&municipio=b%25go')).ids).toEqual([]);
    expect((await buscar('/v1/clinicas?q=clinica&municipio=bog_t')).ids).toEqual([]);
  });

  it('finds every site of a provider by NIT, with or without check digit, or by code', async () => {
    await sede({ codigo: '910010001901', nit: '838000096' });
    await sede({ codigo: '910010001902', nit: '838000096' });
    await sede({ codigo: '910010002001', nit: '900123456' });
    expect((await buscar('/v1/clinicas?q=838.000.096-1')).ids).toEqual([
      '910010001901',
      '910010001902',
    ]);
    expect((await buscar('/v1/clinicas?q=838000096')).ids).toHaveLength(2);
    expect((await buscar('/v1/clinicas?q=9100100020')).ids).toEqual(['910010002001']);
    expect((await buscar('/v1/clinicas?q=910010001902')).ids).toEqual(['910010001902']);
  });

  it('never finds a professional by a cédula', async () => {
    await sede({ codigo: '910010001701', prestador: 'ANA RUIZ', nit: null });
    expect((await app.request('/v1/clinicas?q=52123456')).status).toBe(400);
    expect((await buscar('/v1/clinicas?q=1020304050')).ids).toEqual([]);
  });

  it(`returns at most ${LIMITE_CLINICAS} sites`, async () => {
    for (let i = 0; i < LIMITE_CLINICAS + 5; i++) {
      await sede({ codigo: `9100100019${String(i).padStart(2, '0')}` });
    }
    expect((await buscar('/v1/clinicas?q=clinica')).ids).toHaveLength(LIMITE_CLINICAS);
  });

  it('reads only the newest REPS cut, so sites dropped from the registry stop showing', async () => {
    const viejo = 'Fecha corte REPS: Mar 12 2026  3:11PM';
    const nuevo = 'Fecha corte REPS: Nov 20 2026  9:00AM';
    await sede({ codigo: '910010001901', corte: viejo, actualizado: '2026-04-17T00:00:00Z' });
    await sede({ codigo: '910010001902', corte: viejo, actualizado: '2026-04-17T00:00:00Z' });
    await sede({ codigo: '910010001901', corte: nuevo, actualizado: '2026-11-21T00:00:00Z' });
    expect(await buscar('/v1/clinicas?q=clinica')).toEqual({
      fechaCorte: '2026-11-20',
      ids: ['910010001901'],
    });
    expect((await app.request('/v1/clinicas/910010001902')).status).toBe(404);
  });

  it('answers one site by its code', async () => {
    await sede({ codigo: '910010001901', prestador: 'E.S.E. HOSPITAL SAN RAFAEL' });
    const res = await app.request('/v1/clinicas/910010001901');
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.fechaCorte).toBe('2026-03-12');
    expect(body.clinica).toMatchObject({
      id: '910010001901',
      prestador: 'E.S.E. HOSPITAL SAN RAFAEL',
      nit: '900123456',
      habilitada: true,
    });
    expect((await app.request('/v1/clinicas/910010001999')).status).toBe(404);
  });

  it('uses the name, code, NIT and newest-row indexes', async () => {
    await sql`
      insert into reps_sedes (socrata_id, source_updated_at, codigohabilitacionsede,
        codigoprestador, nombreprestador, nombresede, numeroidentificacion, fecha_corte_reps)
      select 'row-' || n, now() - (n || ' minutes')::interval, lpad(n::text, 12, '9'),
        lpad((n / 3)::text, 10, '9'), 'PRESTADOR ' || md5(n::text), 'SEDE ' || n,
        (800000000 + n)::text, ${CORTE}
      from generate_series(1, 20000) n`;
    await sql`analyze reps_sedes`;
    const plan = async (where: string) =>
      JSON.stringify(
        await sql.unsafe(`explain select codigohabilitacionsede from reps_sedes
        where ${where}`),
      );
    expect(
      await plan(`to_tsvector('simple', regexp_replace(replace(translate(upper(
        coalesce(nombreprestador, '') || ' ' || coalesce(nombresede, '')),
        'ÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÑÇÝàáâãäåèéêëìíîïòóôõöùúûüñçý', 'AAAAAAEEEEIIIIOOOOOUUUUNCYAAAAAAEEEEIIIIOOOOOUUUUNCY'), '.', ''), '[^A-Z0-9]+', ' ', 'g'))
        @@ to_tsquery('simple', 'abc:*')`),
    ).toContain('reps_sedes_nombre_idx');
    expect(await plan(`codigohabilitacionsede = '999999999123'`)).toContain('reps_sedes_sede_idx');
    expect(await plan(`codigoprestador = '9999999123'`)).toContain('reps_sedes_prestador_idx');
    expect(await plan(`numeroidentificacion = '800000123'`)).toContain('reps_sedes_nit_idx');
    expect(
      JSON.stringify(
        await sql.unsafe(
          'explain select fecha_corte_reps from reps_sedes order by source_updated_at desc nulls last limit 1',
        ),
      ),
    ).toContain('reps_sedes_actualizado_idx');
  });

  it('rolls back cleanly', async () => {
    await sql.unsafe(readFileSync('drizzle/rollback/0014_down.sql', 'utf8'));
    const left = await sql`select to_regclass('reps_sedes') as t`;
    expect(left[0].t).toBeNull();
    await sql.unsafe(
      readFileSync('drizzle/0014_reps_sedes.sql', 'utf8').replaceAll(
        '--> statement-breakpoint',
        '',
      ),
    );
  });
});
