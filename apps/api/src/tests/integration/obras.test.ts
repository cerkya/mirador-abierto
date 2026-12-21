import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../../app.js';
import { createDb } from '../../db/client.js';
import { createObrasDeps, LIMITE_OBRAS } from '../../db/obras.js';
import { sinActivas } from '../activas-fakes.js';
import { sinAire } from '../aire-fakes.js';
import { sinClinicas } from '../clinicas-fakes.js';
import { sinEmpresas } from '../empresas-fakes.js';
import { sinMedicamentos } from '../medicamentos-fakes.js';
import { sinParaderos } from '../paraderos-fakes.js';
import { sinPlata } from '../plata-fakes.js';
import { sinPrecios } from '../precios-fakes.js';
import { sinWifi } from '../wifi-fakes.js';
import { adminUrl } from './database-url.js';

const testUrl = adminUrl.replace(/\/[^/]*$/, '/mirador_obras_test');
const { db, sql } = createDb(testUrl);
const app = createApp({
  version: 't',
  checkDb: async () => true,
  latestRuns: async () => new Map(),
  aire: sinAire,
  clinicas: sinClinicas,
  empresas: sinEmpresas,
  medicamentos: sinMedicamentos,
  obras: createObrasDeps(db),
  paraderos: sinParaderos,
  plata: sinPlata,
  precios: sinPrecios,
  wifi: sinWifi,
  activas: sinActivas,
});

type Contrato = {
  id: string;
  ciudad: string;
  tipo?: string;
  objeto?: string;
  inicio?: string;
};

async function contrato({ id, ciudad, tipo = 'Obra', objeto = 'PAVIMENTACION', inicio }: Contrato) {
  await sql`
    insert into secop_contratos (socrata_id, id_contrato, ciudad, tipo_de_contrato,
      objeto_del_contrato, fecha_de_inicio_del_contrato, valor_del_contrato)
    values (${`row-${id}`}, ${id}, ${ciudad}, ${tipo}, ${objeto}, ${inicio ?? null}, '1000')`;
}

async function ids(path: string): Promise<string[]> {
  const res = await app.request(path);
  expect(res.status).toBe(200);
  const body = (await res.json()) as { resultados: { id: string }[] };
  return body.resultados.map((o) => o.id);
}

beforeAll(async () => {
  const admin = postgres(adminUrl, { max: 1 });
  await admin.unsafe('drop database if exists mirador_obras_test with (force)');
  await admin.unsafe('create database mirador_obras_test');
  await admin.end();
  await migrate(db, { migrationsFolder: 'drizzle' });
});

beforeEach(async () => {
  await sql`delete from secop_contratos`;
});

afterAll(async () => {
  await sql.end();
});

describe('GET /v1/obras with Postgres', () => {
  it('finds public works by town prefix, accents aside, newest first', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'Ibagué', inicio: '2024-01-10T00:00:00.000' });
    await contrato({ id: 'CO1.PCCNTR.2', ciudad: 'IBAGUE', inicio: '2025-03-01T00:00:00.000' });
    await contrato({ id: 'CO1.PCCNTR.3', ciudad: 'Ibagué', tipo: 'Prestación de servicios' });
    await contrato({ id: 'CO1.PCCNTR.4', ciudad: 'Bogotá' });
    await contrato({ id: 'CO1.PCCNTR.5', ciudad: 'Ibagué' });
    expect(await ids('/v1/obras?ciudad=ibagu%C3%A9')).toEqual([
      'CO1.PCCNTR.2',
      'CO1.PCCNTR.1',
      'CO1.PCCNTR.5',
    ]);
  });

  it('narrows a town by a word of the description', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'Bogotá', objeto: 'Construcción del puente' });
    await contrato({ id: 'CO1.PCCNTR.2', ciudad: 'Bogotá', objeto: 'PAVIMENTACIÓN VÍA' });
    expect(await ids('/v1/obras?ciudad=Bogota&q=via')).toEqual(['CO1.PCCNTR.2']);
    expect(await ids('/v1/obras?ciudad=Bogota&q=v%C3%ADa%25')).toEqual([]);
  });

  it(`returns at most ${LIMITE_OBRAS} works`, async () => {
    for (let i = 0; i < LIMITE_OBRAS + 5; i++) {
      await contrato({ id: `CO1.PCCNTR.${i}`, ciudad: 'Cali' });
    }
    expect(await ids('/v1/obras?ciudad=Cali')).toHaveLength(LIMITE_OBRAS);
  });

  it('refreshes followed works by id, only public works', async () => {
    await contrato({ id: 'CO1.PCCNTR.1', ciudad: 'Bogotá' });
    await contrato({ id: 'CO1.PCCNTR.2', ciudad: 'Cali', tipo: 'Suministros' });
    expect(await ids('/v1/obras?ids=CO1.PCCNTR.2,CO1.PCCNTR.1,CO1.PCCNTR.9')).toEqual([
      'CO1.PCCNTR.1',
    ]);
  });

  it('uses the partial indexes', async () => {
    await sql`
      insert into secop_contratos (socrata_id, id_contrato, ciudad, tipo_de_contrato)
      select 'row-' || n, 'CO1.PCCNTR.' || n, 'Ciudad ' || (n % 500),
        case when n % 10 = 0 then 'Obra' else 'Suministros' end
      from generate_series(1, 20000) n`;
    await sql`analyze secop_contratos`;
    const ciudad = await sql.unsafe(`explain select id_contrato from secop_contratos
      where tipo_de_contrato = 'Obra'
        and translate(upper(ciudad), 'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNAEIOUUN') like 'CIUDAD 12%'`);
    const id = await sql.unsafe(`explain select id_contrato from secop_contratos
      where tipo_de_contrato = 'Obra' and id_contrato in ('CO1.PCCNTR.10')`);
    expect(JSON.stringify(ciudad)).toContain('secop_contratos_obras_ciudad_idx');
    expect(JSON.stringify(id)).toContain('secop_contratos_obras_id_idx');
  });
});
