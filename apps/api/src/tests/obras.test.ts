import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { MAX_IDS, parseConsultaObras } from '../obras/consulta.js';
import { armarObra } from '../obras/obra.js';
import type { ConsultaObras, ObrasDeps } from '../obras/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { conObras, filaObra } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(obras: ObrasDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas: sinClinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
  });
}

describe('parseConsultaObras', () => {
  it('reads a town prefix without accents and an optional word', () => {
    expect(parseConsultaObras({ ciudad: ' Ibagué ' })).toEqual({
      tipo: 'ciudad',
      ciudad: 'IBAGUE',
      texto: null,
    });
    expect(parseConsultaObras({ ciudad: 'bogotá', q: 'vía  peatonal' })).toEqual({
      tipo: 'ciudad',
      ciudad: 'BOGOTA',
      texto: 'VIA PEATONAL',
    });
  });

  it('reads followed contract ids, without repeats', () => {
    expect(parseConsultaObras({ ids: 'CO1.PCCNTR.1, CO1.PCCNTR.2,CO1.PCCNTR.1' })).toEqual({
      tipo: 'ids',
      ids: ['CO1.PCCNTR.1', 'CO1.PCCNTR.2'],
    });
  });

  it.each([
    {},
    { ciudad: 'Bo' },
    { ciudad: '123' },
    { ciudad: 'x'.repeat(61) },
    { ciudad: 'Bogotá', q: 'ab' },
    { q: 'puente' },
    { ids: '' },
    { ids: 'CO1.PCCNTR.1;drop' },
    { ids: 'CO1.PCCNTR.1', ciudad: 'Bogotá' },
    { ids: Array.from({ length: MAX_IDS + 1 }, (_, i) => `CO1.PCCNTR.${i}`).join(',') },
  ])('rejects %j', (query) => {
    expect(parseConsultaObras(query)).toBeNull();
  });
});

describe('armarObra', () => {
  it('turns a SECOP row into a public work', () => {
    expect(armarObra(filaObra())).toEqual({
      id: 'CO1.PCCNTR.1047102',
      objeto: 'MANTENIMIENTO Y REPARACIONES LOCATIVAS DE LAS CORREGIDURIAS',
      entidad: 'ALCALDIA MUNICIPIO DE IBAGUE',
      ciudad: 'Ibagué',
      departamento: 'Tolima',
      estado: 'En ejecución',
      valor: 42299433,
      pagado: 0,
      inicio: '2019-07-26',
      fin: '2019-10-15',
      contratista: 'SIPCO SAS',
      url: 'https://community.secop.gov.co/Public/Tendering/OpportunityDetail/Index?noticeUID=CO1.NTC.876109',
      actualizado: '2026-11-30T09:00:00.000Z',
    });
  });

  it('falls back to the process description and drops odd values', () => {
    const obra = armarObra(
      filaObra({
        objeto_del_contrato: '  ',
        valor_del_contrato: 'No definido',
        valor_pagado: null,
        fecha_de_fin_del_contrato: null,
        urlproceso: 'javascript:alert(1)',
        source_updated_at: null,
      }),
    );
    expect(obra).toMatchObject({
      objeto: 'CONTRATAR EL MANTENIMIENTO',
      valor: null,
      pagado: null,
      fin: null,
      url: null,
      actualizado: null,
    });
  });

  it('skips a work with no description', () => {
    expect(
      armarObra(filaObra({ objeto_del_contrato: null, descripcion_del_proceso: null })),
    ).toBeNull();
  });
});

describe('GET /v1/obras', () => {
  it('lists the works of a town', async () => {
    const vistas: ConsultaObras[] = [];
    const res = await appWith(conObras([filaObra()], vistas)).request(
      '/v1/obras?ciudad=Ibagu%C3%A9&q=v%C3%ADa',
    );
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.resultados).toHaveLength(1);
    expect(body.resultados[0].id).toBe('CO1.PCCNTR.1047102');
    expect(vistas).toEqual([{ tipo: 'ciudad', ciudad: 'IBAGUE', texto: 'VIA' }]);
  });

  it('refreshes followed works by id', async () => {
    const vistas: ConsultaObras[] = [];
    const res = await appWith(conObras([filaObra()], vistas)).request(
      '/v1/obras?ids=CO1.PCCNTR.1047102',
    );
    expect(res.status).toBe(200);
    expect(vistas).toEqual([{ tipo: 'ids', ids: ['CO1.PCCNTR.1047102'] }]);
  });

  it('rejects a bad query', async () => {
    const res = await appWith(conObras([])).request('/v1/obras?ciudad=B');
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
  });

  it('answers 503 when the database fails', async () => {
    const res = await appWith({
      buscar: async () => {
        throw new Error('down');
      },
    }).request('/v1/obras?ciudad=Bogot%C3%A1');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'obras_unavailable' });
  });
});
