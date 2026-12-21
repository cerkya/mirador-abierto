import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createPlataDeps } from '../../db/plata.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinObras } from '../obras-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_plata_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
  version: 't',
  checkDb: async () => true,
  latestRuns: async () => new Map(),
  aire: sinAire,
  clinicas: sinClinicas,
  empresas: sinEmpresas,
  medicamentos: sinMedicamentos,
  obras: sinObras,
  paraderos: sinParaderos,
  plata: createPlataDeps(db),
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
  now: () => new Date('2026-11-30T12:00:00Z'),
});

type Contrato = {
  id: string;
  ciudad: string;
  valor?: string | null;
  orden?: string;
  firma?: string;
  tipo?: string;
  entidad?: string;
  departamento?: string;
  objeto?: string;
};

let n = 0;
async function contrato({
  id,
  ciudad,
  valor = '1000',
  orden = 'Territorial',
  firma = '2026-03-01T18:00:00.000',
  tipo = 'Prestación de servicios',
  entidad = 'ALCALDIA',
  departamento = 'Tolima',
  objeto = 'OBJETO',
}: Contrato) {
  n += 1;
  await sql`
    insert into secop_contratos (socrata_id, id_contrato, ciudad, departamento, orden,
      nombre_entidad, tipo_de_contrato, objeto_del_contrato, valor_del_contrato,
      fecha_de_firma, proveedor_adjudicado, urlproceso)
    values (${`row-${n}`}, ${id}, ${ciudad}, ${departamento}, ${orden}, ${entidad}, ${tipo},
      ${objeto}, ${valor}, ${firma}, 'PROVEEDOR', 'https://secop.test/x')`;
}

async function consultar(path: string) {
  const res = await app.request(path);
  expect(res.status).toBe(200);
  return (await res.json()) as {
    plata: {
      ciudad: string;
      departamento: string | null;
      anio: number;
      total: number;
      contratos: number;
      porTipo: { tipo: string; total: number; contratos: number }[];
      porEntidad: { entidad: string; total: number; contratos: number }[];
      mayores: { id: string; valor: number }[];
    } | null;
    otras: string[];
  };
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_plata_test with (force)');
  await admin.unsafe('create database mirador_plata_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from secop_contratos`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/plata with Postgres', () => {
  it('sums a town for the year, Territorial only, accents aside', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'Ibagué', valor: '100.6' });
    await contrato({ id: 'CO1.PCCNTR.2', ciudad: 'IBAGUE', valor: '200' });
    await contrato({ id: 'CO1.PCCNTR.3', ciudad: 'Ibagué', orden: 'Nacional', valor: '5000' });
    await contrato({ id: 'CO1.PCCNTR.4', ciudad: 'Ibagué', firma: '2025-12-31T23:00:00.000' });
    await contrato({ id: 'CO1.PCCNTR.5', ciudad: 'Ibagué', firma: '2027-01-01T00:00:00.000' });
    await contrato({ id: 'CO1.PCCNTR.6', ciudad: 'Bogotá', valor: '9000' });
    const { plata, otras } = await consultar('/v1/plata?ciudad=ibagu%C3%A9');
    expect(plata).toMatchObject({
      departamento: 'Tolima',
      anio: 2026,
      total: 301,
      contratos: 2,
    });
    expect(otras).toEqual([]);
  });

  it('filters by the requested year', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'Cali', valor: '10' });
    await contrato({
      id: 'CO1.PCCNTR.2',
      ciudad: 'Cali',
      valor: '70',
      firma: '2025-06-01T00:00:00.000',
    });
    const { plata } = await consultar('/v1/plata?ciudad=Cali&anio=2025');
    expect(plata).toMatchObject({ anio: 2025, total: 70, contratos: 1 });
  });

  it('prefers the exact town over a bigger prefix match, and lists the others', async () => {
    for (let i = 0; i < 3; i++) {
      await contrato({ id: `CO1.PCCNTR.${i}`, ciudad: 'Ibagué rural' });
    }
    await contrato({ id: 'CO1.PCCNTR.10', ciudad: 'Ibagué' });
    const { plata, otras } = await consultar('/v1/plata?ciudad=Ibague');
    expect(plata).toMatchObject({ ciudad: 'Ibagué', contratos: 1 });
    expect(otras).toEqual(['Ibagué rural']);
  });

  it('picks the town with the most contracts when none is exact', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'San Andrés' });
    for (let i = 0; i < 3; i++) {
      await contrato({ id: `CO1.PCCNTR.2${i}`, ciudad: 'San José' });
    }
    for (let i = 0; i < 2; i++) {
      await contrato({ id: `CO1.PCCNTR.3${i}`, ciudad: 'San Gil' });
    }
    await contrato({ id: 'CO1.PCCNTR.40', ciudad: 'NO DEFINIDO' });
    await contrato({ id: 'CO1.PCCNTR.41', ciudad: 'San Pedro', orden: 'Nacional' });
    const { plata, otras } = await consultar('/v1/plata?ciudad=San');
    expect(plata?.ciudad).toBe('San José');
    expect(otras).toEqual(['San Gil', 'San Andrés']);
  });

  it('keeps at most 5 other towns and escapes like wildcards', async () => {
    for (let i = 0; i < 8; i++) {
      await contrato({ id: `CO1.PCCNTR.${i}`, ciudad: `Villa ${i}` });
    }
    const { otras } = await consultar('/v1/plata?ciudad=Villa');
    expect(otras).toHaveLength(5);
    expect(await consultar('/v1/plata?ciudad=Vil%25')).toEqual({ plata: null, otras: [] });
  });

  it('answers a null summary when nothing matches', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'NO DEFINIDO' });
    expect(await consultar('/v1/plata?ciudad=No%20definido')).toEqual({ plata: null, otras: [] });
    expect(await consultar('/v1/plata?ciudad=Zzzz')).toEqual({ plata: null, otras: [] });
  });

  it('ranks types, entities and the biggest contracts, ignoring junk amounts', async () => {
    const tipos = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
    for (const [i, tipo] of tipos.entries()) {
      await contrato({
        id: `CO1.PCCNTR.${i}`,
        ciudad: 'Cali',
        tipo,
        entidad: `ENTIDAD ${tipo}`,
        valor: String((i + 1) * 100),
      });
    }
    await contrato({ id: 'CO1.PCCNTR.90', ciudad: 'Cali', tipo: 'A', valor: 'No definido' });
    await contrato({ id: 'CO1.PCCNTR.91', ciudad: 'Cali', tipo: 'A', valor: '9e12' });
    await contrato({ id: 'CO1.PCCNTR.92', ciudad: 'Cali', tipo: 'A', valor: null });
    const { plata } = await consultar('/v1/plata?ciudad=Cali');
    expect(plata?.contratos).toBe(10);
    expect(plata?.total).toBe(2800);
    expect(plata?.porTipo.map((t) => t.tipo)).toEqual(['G', 'F', 'E', 'D', 'C', 'B']);
    expect(plata?.porTipo[0]).toEqual({ tipo: 'G', total: 700, contratos: 1 });
    expect(plata?.porEntidad.map((e) => e.entidad)).toEqual([
      'ENTIDAD G',
      'ENTIDAD F',
      'ENTIDAD E',
      'ENTIDAD D',
      'ENTIDAD C',
    ]);
    expect(plata?.mayores.map((m) => [m.id, m.valor])).toEqual([
      ['CO1.PCCNTR.6', 700],
      ['CO1.PCCNTR.5', 600],
      ['CO1.PCCNTR.4', 500],
      ['CO1.PCCNTR.3', 400],
      ['CO1.PCCNTR.2', 300],
    ]);
  });

  it('uses the partial index', async () => {
    await sql`
      insert into secop_contratos (socrata_id, id_contrato, ciudad, orden, fecha_de_firma)
      select 'row-' || g, 'CO1.PCCNTR.' || g, 'Ciudad ' || (g % 500),
        case when g % 2 = 0 then 'Territorial' else 'Nacional' end,
        '2026-03-01T00:00:00.000'
      from generate_series(1, 20000) g`;
    await sql`analyze secop_contratos`;
    const plan = await sql.unsafe(`explain select id_contrato from secop_contratos
      where orden = 'Territorial'
        and fecha_de_firma >= '2026-01-01' and fecha_de_firma < '2027-01-01'
        and translate(upper(ciudad), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN') = 'CIUDAD 12'`);
    expect(JSON.stringify(plan)).toContain('secop_contratos_plata_ciudad_idx');
  });
});
