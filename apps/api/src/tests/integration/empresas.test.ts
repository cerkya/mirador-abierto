import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createEmpresasDeps } from '../../db/empresas.js';
import { createMedicamentosDeps } from '../../db/medicamentos.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_empresas_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
  version: 't',
  checkDb: async () => true,
  latestRuns: async () => new Map(),
  aire: sinAire,
  clinicas: sinClinicas,
  empresas: createEmpresasDeps(db),
  medicamentos: createMedicamentosDeps(db),
  obras: sinObras,
  paraderos: sinParaderos,
  plata: sinPlata,
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
  anonimosPorMinuto: 10_000,
  now: () => new Date('2026-11-29T12:00:00Z'),
});

type Fila = {
  id: string;
  nit?: string;
  dv?: string;
  nombre: string;
  camara?: string;
  desde?: string;
  estado?: string;
  renovado?: string;
  categoria?: string;
  clase?: string;
};

const PRINCIPAL = 'SOCIEDAD ó PERSONA JURIDICA PRINCIPAL ó ESAL';

async function rues(filas: Fila[]) {
  for (const f of filas) {
    await sql`
      insert into rues_matriculas (socrata_id, nit, digito_verificacion, razon_social,
        camara_comercio, fecha_matricula, estado_matricula, ultimo_ano_renovado,
        categoria_matricula, clase_identificacion)
      values (${f.id}, ${f.nit ?? ''}, ${f.dv ?? ''}, ${f.nombre}, ${f.camara ?? 'BOGOTA'},
        ${f.desde ?? '19450101'}, ${f.estado ?? 'ACTIVA'}, ${f.renovado ?? '2026'},
        ${f.categoria ?? PRINCIPAL}, ${f.clase ?? 'NIT'})`;
  }
}

async function get(path: string) {
  const res = await app.request(path);
  return { status: res.status, body: await res.json() };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_empresas_test with (force)');
  await admin.unsafe('create database mirador_empresas_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });

  await rues([
    {
      id: 'r1',
      nit: '890903938',
      dv: '8',
      nombre: 'BANCOLOMBIA S.A,  ADEMÁS PODRÁ GIRAR',
      camara: 'MEDELLIN PARA ANTIOQUIA',
      desde: '19450101',
    },
    { id: 'r2', nit: '900100100', dv: '1', nombre: 'Panadería La Esquina S.A.S.' },
    { id: 'r3', nit: '900100200', dv: '2', nombre: 'PANADERIA LA ESQUINA DEL SUR SAS' },
    { id: 'r4', nit: '900100300', dv: '3', nombre: 'PEÑALOZA HERMANOS LTDA', estado: 'CANCELADA' },
    { id: 'r5', nit: '', nombre: 'PANADERIA JUAN PEREZ', clase: 'CEDULA DE CIUDADANIA' },
    { id: 'r6', nit: '900200100', dv: '4', nombre: 'VIEJA LTDA', renovado: '2021' },
    {
      id: 'r7',
      nit: '900300100',
      dv: '5',
      nombre: 'MULTADA SAS',
      renovado: '9999',
    },
    {
      id: 'r8',
      nit: '900400100',
      dv: '6',
      nombre: 'TRASLADO SAS',
      estado: 'CANCELADA',
      renovado: '2018',
      camara: 'CALI',
    },
    {
      id: 'r9',
      nit: '900400100',
      dv: '6',
      nombre: 'TRASLADO SAS',
      estado: 'ACTIVA',
      renovado: '2026',
      camara: 'BOGOTA',
    },
    {
      id: 'r10',
      nit: '900400100',
      dv: '6',
      nombre: 'TRASLADO SAS SUCURSAL',
      estado: 'ACTIVA',
      renovado: '2026',
      categoria: 'SUCURSAL',
      camara: 'MEDELLIN',
    },
    {
      id: 'r11',
      nit: '900500100',
      dv: '7',
      nombre: 'CANCELADA ZETA SAS',
      estado: 'CANCELADA',
      renovado: '2019',
    },
    {
      id: 'r12',
      nit: '900500100',
      dv: '7',
      nombre: 'CANCELADA ZETA SAS',
      estado: 'CANCELADA',
      renovado: '2020',
    },
  ]);
  await sql`
    insert into superfinanciera_entidades (socrata_id, tipo_entidad, razon_social, ciudad, numeroidentificacion)
    values ('s1', '1', 'BANCOLOMBIA S.A.', 'MEDELLIN', '890903938'),
           ('s2', '1', 'SOLO SFC SA', 'BOGOTA', '860000001')`;
  await sql`
    insert into secop_multas (socrata_id, nombre_proveedor_objeto_de, nombre_entidad_creadora, valor, fecha_evento, tipo_de_sancion, estado)
    values ('m1', 'Multada S.A.S.', 'ALCALDIA', '100', '2025-05-03T00:00:00.000', 'MULTA', 'ACTIVA'),
           ('m2', 'MULTADA SAS', 'ALCALDIA', '200', '2026-03-12T00:00:00.000', 'MULTA', 'ACTIVA'),
           ('m3', 'MULTADA SAS DEL NORTE', 'ALCALDIA', '300', '2026-09-01T00:00:00.000', 'MULTA', 'ACTIVA')`;
  await sql`
    insert into superfinanciera_entidades (socrata_id, tipo_entidad, cod_entidad, razon_social, ciudad, numeroidentificacion)
    values ('s3', '1', '2', 'BANCO ASEGURADO SA', 'BOGOTA', '860000002')`;
  await sql`
    insert into fogafin_entidades (socrata_id, codigo_tipo_entidad_de_la, codigo_entidad_de_la, nombre_entidad_de_la)
    values ('f1', '1', '2', 'BANCO ASEGURADO'),
           ('f2', '1', '99', 'OTRO BANCO')`;
  await sql`
    insert into fogacoop_cooperativas (socrata_id, nit, razonsocial, inscrita)
    values ('c1', '900100100', 'Panadería La Esquina S.A.S.', 'Inscrita')`;
  await sql`
    insert into supersolidaria_entidades (socrata_id, nit, nombreentidad, nombretipo, fechaultirepo)
    values ('ss1', '900200100', 'VIEJA LTDA', 'Fondos de empleados', '2025-12-31T17:00:00.000'),
           ('ss2', '900200100', 'VIEJA LTDA', 'Multiactiva con ahorro y credito', '2026-09-30T17:00:00.000'),
           ('ss3', '900300100', 'MULTADA SAS', 'Multiactiva sin seccion de ahorro', '2026-09-30T17:00:00.000'),
           ('ss4', '900400100', 'TRASLADO SAS', 'Multiactiva con ahorro y credito', '2026-09-30T17:00:00.000'),
           ('ss5', '900400100', 'TRASLADO SAS', 'Fondos de empleados', '2026-12-31T17:00:00.000')`;
  await sql`
    insert into sic_sanciones (socrata_id, multado, fecha_emitida, res_sancion)
    values ('x1', 'Multada S.A.S.', '2023-01-31T00:00:00.000', '1'),
           ('x2', 'MULTADA SAS', '2025-06-30T00:00:00.000', '2'),
           ('x3', 'MULTADA SAS DEL NORTE', '2026-01-01T00:00:00.000', '3')`;
});

afterAll(async () => {
  await sql.end();
});

describe('migration 0005', () => {
  it('creates the partial prefix index', async () => {
    const [{ definicion }] = await sql`
      select indexdef as definicion from pg_indexes
      where indexname = 'rues_matriculas_nombre_prefix_idx'`;
    expect(definicion).toContain('text_pattern_ops');
    expect(definicion).toContain("clase_identificacion = 'NIT'");
  });

  it('is used by the name search plan', async () => {
    await sql.begin(async (tx) => {
      await tx`set local enable_seqscan = off`;
      const plan = await tx`
        explain select nit from rues_matriculas
        where clase_identificacion = 'NIT'
          and translate(upper(razon_social), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN') like 'PANA%'`;
      expect(plan.map((r) => r['QUERY PLAN']).join('\n')).toContain(
        'rues_matriculas_nombre_prefix_idx',
      );
    });
  });
});

describe('GET /v1/empresas', () => {
  it('finds a company by NIT with dots and check digit', async () => {
    const { status, body } = await get('/v1/empresas?q=890.903.938-8');
    expect(status).toBe(200);
    expect(body).toEqual({
      resultados: [
        {
          nit: '890903938',
          dv: '8',
          nombre: 'BANCOLOMBIA S.A, ADEMÁS PODRÁ GIRAR',
          ciudad: 'MEDELLIN PARA ANTIOQUIA',
          desde: '1945-01-01',
          estado: 'ACTIVA',
          renovado: '2026',
        },
      ],
    });
  });

  it('finds a company by the NIT with the check digit glued', async () => {
    const { body } = await get('/v1/empresas?q=8909039388');
    expect(body.resultados.map((r: { nit: string }) => r.nit)).toEqual(['890903938']);
  });

  it('answers an empty list for an unknown NIT', async () => {
    const { status, body } = await get('/v1/empresas?q=811111111');
    expect(status).toBe(200);
    expect(body).toEqual({ resultados: [] });
  });

  it('searches by name prefix ignoring accents and case', async () => {
    for (const q of ['panaderia', 'PANADERÍA la', 'Panadería La Esquina']) {
      const { body } = await get(`/v1/empresas?q=${encodeURIComponent(q)}`);
      expect(body.resultados.map((r: { nit: string }) => r.nit).sort()).toEqual([
        '900100100',
        '900100200',
      ]);
    }
  });

  it('matches an accented stored name from an unaccented query', async () => {
    const { body } = await get('/v1/empresas?q=penaloza');
    expect(body.resultados.map((r: { nit: string }) => r.nit)).toEqual(['900100300']);
    const accented = await get(`/v1/empresas?q=${encodeURIComponent('Peñaloza')}`);
    expect(accented.body.resultados).toHaveLength(1);
  });

  it('excludes natural persons', async () => {
    const { body } = await get('/v1/empresas?q=panaderia+juan');
    expect(body).toEqual({ resultados: [] });
  });

  it('returns one row per NIT, preferring the principal active registration', async () => {
    const { body } = await get('/v1/empresas?q=traslado');
    expect(body.resultados).toEqual([
      {
        nit: '900400100',
        dv: '6',
        nombre: 'TRASLADO SAS',
        ciudad: 'BOGOTA',
        desde: '1945-01-01',
        estado: 'ACTIVA',
        renovado: '2026',
      },
    ]);
  });

  it('lists active companies before cancelled ones, limited to 10', async () => {
    const { body } = await get('/v1/empresas?q=pe%C3%B1a');
    expect(body.resultados.map((r: { estado: string }) => r.estado)).toEqual(['CANCELADA']);
    const activeFirst = await get('/v1/empresas?q=vie');
    expect(activeFirst.body.resultados).toHaveLength(1);
    await rues(
      Array.from({ length: 12 }, (_, i) => ({
        id: `lim${i}`,
        nit: `91000${String(i).padStart(4, '0')}`,
        nombre: `LIMITE ${String(i).padStart(2, '0')} SAS`,
        estado: i === 0 ? 'CANCELADA' : 'ACTIVA',
      })),
    );
    const { body: limited } = await get('/v1/empresas?q=limite');
    expect(limited.resultados).toHaveLength(10);
    expect(limited.resultados.every((r: { estado: string }) => r.estado === 'ACTIVA')).toBe(true);
    const names = limited.resultados.map((r: { nombre: string }) => r.nombre);
    expect(names).toEqual([...names].sort());
  });

  it('treats LIKE wildcards in the query literally', async () => {
    const { body } = await get('/v1/empresas?q=pan%25');
    expect(body).toEqual({ resultados: [] });
    const underscores = await get('/v1/empresas?q=pa_aderia');
    expect(underscores.body).toEqual({ resultados: [] });
  });

  it('answers 400 q_invalida for a too-short name', async () => {
    const { status, body } = await get('/v1/empresas?q=pa');
    expect(status).toBe(400);
    expect(body).toEqual({ error: 'q_invalida' });
  });
});

describe('GET /v1/empresas/:nit', () => {
  function estados(body: { fuentes: { id: string; estado: string }[] }) {
    return Object.fromEntries(body.fuentes.map((f) => [f.id, f.estado]));
  }

  it('answers sfc for a Superfinanciera entity, with the RUES data', async () => {
    const { status, body } = await get('/v1/empresas/890.903.938-8');
    expect(status).toBe(200);
    expect(body.veredicto).toBe('sfc');
    expect(body.empresa.nombre).toBe('BANCOLOMBIA S.A, ADEMÁS PODRÁ GIRAR');
    expect(body.fuentes[0]).toEqual({
      id: 'rues',
      nombre: 'RUES · Cámara de Comercio',
      estado: 'ok',
      detalle: 'Activa, renovó en 2026 · MEDELLIN PARA ANTIOQUIA',
    });
    expect(body.fuentes[1].estado).toBe('ok');
  });

  it('answers sfc with the Superfinanciera data when RUES has no row', async () => {
    const { body } = await get('/v1/empresas/860000001');
    expect(body.veredicto).toBe('sfc');
    expect(body.empresa).toEqual({
      nit: '860000001',
      dv: null,
      nombre: 'SOLO SFC SA',
      ciudad: 'BOGOTA',
      desde: null,
      estado: null,
      renovado: null,
    });
  });

  it('answers noacc for an active renewed company that is not supervised', async () => {
    const { body } = await get('/v1/empresas/900100100');
    expect(body.veredicto).toBe('noacc');
    expect(estados(body)).toMatchObject({ rues: 'ok', superfinanciera: 'no_aparece' });
  });

  it('answers sol for a savings cooperative even when its registration lapsed', async () => {
    const { body } = await get('/v1/empresas/900200100');
    expect(body.empresa.renovado).toBe('2021');
    expect(body.veredicto).toBe('sol');
  });

  it('treats a junk renewal year as not renewed', async () => {
    const { body } = await get('/v1/empresas/900300100');
    expect(body.empresa.renovado).toBeNull();
    expect(body.veredicto).toBe('norenov');
  });

  it('answers cancelada when only cancelled registrations exist', async () => {
    const { body } = await get('/v1/empresas/900500100');
    expect(body.veredicto).toBe('cancelada');
    expect(body.empresa.renovado).toBe('2020');
  });

  it('picks the principal active registration among several for one NIT', async () => {
    const { body } = await get('/v1/empresas/900400100');
    expect(body.veredicto).toBe('noacc');
    expect(body.empresa.ciudad).toBe('BOGOTA');
  });

  it('answers none with empresa null for an unknown NIT', async () => {
    const { status, body } = await get('/v1/empresas/811111111');
    expect(status).toBe(200);
    expect(body.empresa).toBeNull();
    expect(body.veredicto).toBe('none');
    expect(body.fuentes).toHaveLength(6);
  });

  it('flags SECOP fines matched by normalized name, without changing the verdict', async () => {
    const { body } = await get('/v1/empresas/900300100');
    expect(body.fuentes[5]).toEqual({
      id: 'secop_multas',
      nombre: 'SECOP · multas',
      estado: 'alerta',
      detalle: '2 multas registradas, la última en 2026.',
    });
    expect(body.veredicto).toBe('norenov');
  });

  it('does not attach another company fines by shared name start', async () => {
    const { body } = await get('/v1/empresas/900100200');
    expect(body.fuentes[5].estado).toBe('ok');
  });

  it('reads only the latest Supersolidaria row of the entity', async () => {
    const { body } = await get('/v1/empresas/900200100');
    expect(body.fuentes[2]).toEqual({
      id: 'supersolidaria',
      nombre: 'Supersolidaria',
      estado: 'ok',
      detalle: 'La vigila la Supersolidaria. Puede recibir ahorros.',
    });
    const traslado = await get('/v1/empresas/900400100');
    expect(traslado.body.fuentes[2].detalle).toBe('La vigila la Supersolidaria.');
  });

  it('does not offer savings for a type without a savings section', async () => {
    const { body } = await get('/v1/empresas/900300100');
    expect(body.fuentes[2].detalle).toBe('La vigila la Supersolidaria.');
  });

  it('says no_aparece for an entity Supersolidaria does not list', async () => {
    const { body } = await get('/v1/empresas/900100200');
    expect(body.fuentes[2]).toMatchObject({ estado: 'no_aparece' });
  });

  it('finds deposit insurance through Fogacoop by NIT', async () => {
    const { body } = await get('/v1/empresas/900100100');
    expect(body.fuentes[3]).toEqual({
      id: 'fogafin',
      nombre: 'Fogafín / Fogacoop · seguro de depósitos',
      estado: 'ok',
      detalle: 'Sus ahorros tienen seguro de depósitos.',
    });
  });

  it('finds deposit insurance through Fogafín by the Superfinanciera entity code', async () => {
    const { body } = await get('/v1/empresas/860000002');
    expect(body.fuentes[3].estado).toBe('ok');
    const sinSeguro = await get('/v1/empresas/860000001');
    expect(sinSeguro.body.fuentes[3]).toMatchObject({
      estado: 'no_aparece',
      detalle: 'No está en este registro.',
    });
  });

  it('says a company with no fines has none, and flags SIC fines by name only', async () => {
    const limpia = await get('/v1/empresas/900100100');
    expect(limpia.body.fuentes[4]).toEqual({
      id: 'sic',
      nombre: 'SIC · sanciones',
      estado: 'ok',
      detalle: 'No tiene multas registradas. Se busca solo por el nombre.',
    });
    expect(limpia.body.fuentes[5]).toEqual({
      id: 'secop_multas',
      nombre: 'SECOP · multas',
      estado: 'ok',
      detalle: 'No tiene multas registradas.',
    });
    const multada = await get('/v1/empresas/900300100');
    expect(multada.body.fuentes[4]).toEqual({
      id: 'sic',
      nombre: 'SIC · sanciones',
      estado: 'alerta',
      detalle: '2 multas registradas, la última en 2025. Se busca solo por el nombre.',
    });
    expect(multada.body.fuentes[5].detalle).toBe('2 multas registradas, la última en 2026.');
  });

  it('answers 400 q_invalida for a non-NIT', async () => {
    const { status, body } = await get('/v1/empresas/abc');
    expect(status).toBe(400);
    expect(body).toEqual({ error: 'q_invalida' });
  });
});
