import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { armarClinica, fechaCorte, URL_REPS } from '../clinicas/clinica.js';
import { parseConsultaClinicas } from '../clinicas/consulta.js';
import type { ClinicasDeps, ConsultaClinicas } from '../clinicas/types.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { CORTE, conClinicas, filaClinica, sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

function appWith(clinicas: ClinicasDeps) {
  return createApp({
    version: 't',
    checkDb: async () => true,
    latestRuns: async () => new Map(),
    aire: sinAire,
    clinicas,
    empresas: sinEmpresas,
    medicamentos: sinMedicamentos,
    obras: sinObras,
    paraderos: sinParaderos,
    plata: sinPlata,
    precios: sinPrecios,
    wifi: sinWifi,
    activas: sinActivas,
  });
}

describe('parseConsultaClinicas', () => {
  it('reads a name as words without accents, case or punctuation', () => {
    expect(parseConsultaClinicas({ q: ' Clínica  san-Rafael%_ ' })).toEqual({
      tipo: 'nombre',
      palabras: ['CLINICA', 'SAN', 'RAFAEL'],
      municipio: null,
    });
  });

  it('joins dotted initials and splits other punctuation, as the index does', () => {
    expect(parseConsultaClinicas({ q: 'E.S.E. Hospital S.A.S IPS/Norte' })).toEqual({
      tipo: 'nombre',
      palabras: ['ESE', 'HOSPITAL', 'SAS', 'IPS', 'NORTE'],
      municipio: null,
    });
  });

  it('reads an optional town without accents', () => {
    expect(parseConsultaClinicas({ q: 'hospital', municipio: ' Bogotá ' })).toEqual({
      tipo: 'nombre',
      palabras: ['HOSPITAL'],
      municipio: 'BOGOTA',
    });
  });

  it('reads a company NIT with or without its check digit', () => {
    expect(parseConsultaClinicas({ q: '838.000.096-1' })).toEqual({
      tipo: 'numero',
      numero: '8380000961',
      nit: '838000096',
      municipio: null,
    });
    expect(parseConsultaClinicas({ q: '838000096' })).toEqual({
      tipo: 'numero',
      numero: '838000096',
      nit: '838000096',
      municipio: null,
    });
  });

  it('reads a REPS site code, which is never a NIT', () => {
    expect(parseConsultaClinicas({ q: '910010001901' })).toEqual({
      tipo: 'numero',
      numero: '910010001901',
      nit: null,
      municipio: null,
    });
  });

  it('never treats a cédula as a NIT', () => {
    expect(parseConsultaClinicas({ q: '1020304050' })).toEqual({
      tipo: 'numero',
      numero: '1020304050',
      nit: null,
      municipio: null,
    });
  });

  it.each([
    {},
    { q: '' },
    { q: 'ab' },
    { q: '%%%' },
    { q: '12345' },
    { q: '1234567890123' },
    { q: 'x'.repeat(61) },
    { q: 'hospital', municipio: 'Bo' },
    { q: 'αβγδ' },
  ])('rejects %j', (query) => {
    expect(parseConsultaClinicas(query)).toBeNull();
  });
});

describe('armarClinica', () => {
  it('shapes a site in plain fields, always enabled, with the REPS link', () => {
    expect(armarClinica(filaClinica())).toEqual({
      id: '910010001901',
      codigoPrestador: '9100100019',
      prestador: 'E.S.E. HOSPITAL SAN RAFAEL DE LETICIA',
      sede: 'E.S.E. HOSPITAL SAN RAFAEL',
      nit: '838000096',
      direccion: 'CRA 10 # 13-78',
      municipio: 'LETICIA',
      departamento: 'Amazonas',
      clase: 'Instituciones Prestadoras de Servicios de Salud - IPS',
      naturaleza: 'Pública',
      ese: true,
      habilitada: true,
      servicios: null,
      urlReps: URL_REPS,
    });
  });

  it('keeps exactly the same fields when the site has no phone or pin', () => {
    expect(Object.keys(armarClinica(filaClinica()) ?? {})).toEqual([
      'id',
      'codigoPrestador',
      'prestador',
      'sede',
      'nit',
      'direccion',
      'municipio',
      'departamento',
      'clase',
      'naturaleza',
      'ese',
      'habilitada',
      'servicios',
      'urlReps',
    ]);
  });

  it('adds the phone and the pin of a company site', () => {
    expect(
      armarClinica(
        filaClinica({ t_lefonosede: '6016911477', latitud: 4.6686, longitud: -74.0565 }),
      ),
    ).toMatchObject({ telefono: '6016911477', latitud: 4.6686, longitud: -74.0565 });
  });

  it('never gives the phone or pin of a site without a company NIT', () => {
    const c = armarClinica(
      filaClinica({
        numeroidentificacion: null,
        t_lefonosede: '3203016139',
        latitud: 4.6686,
        longitud: -74.0565,
      }),
    );
    expect(c).not.toHaveProperty('telefono');
    expect(c).not.toHaveProperty('latitud');
    expect(c).not.toHaveProperty('longitud');
  });

  it('gives a pin only with both coordinates', () => {
    const c = armarClinica(filaClinica({ latitud: 4.6686, longitud: null }));
    expect(c).not.toHaveProperty('latitud');
    expect(c).not.toHaveProperty('longitud');
  });

  it('falls back to the site name and drops a site name equal to the provider', () => {
    const c = armarClinica(
      filaClinica({
        nombreprestador: null,
        nombresede: 'ANA RUIZ',
        ese: 'NO',
        direcci_nsede: null,
      }),
    );
    expect(c).toMatchObject({ prestador: 'ANA RUIZ', sede: null, ese: false, direccion: null });
  });

  it('skips a site without any name', () => {
    expect(armarClinica(filaClinica({ nombreprestador: ' ', nombresede: null }))).toBeNull();
  });

  it('reads the REPS cut-off date', () => {
    expect(fechaCorte(CORTE)).toBe('2026-03-12');
    expect(fechaCorte('Fecha corte REPS: Dec  1 2026 10:00AM')).toBe('2026-12-01');
    expect(fechaCorte('sin fecha')).toBeNull();
    expect(fechaCorte(null)).toBeNull();
  });
});

describe('GET /v1/clinicas', () => {
  it('answers up to the found sites with the cut-off date', async () => {
    const vistas: (ConsultaClinicas | string)[] = [];
    const res = await appWith(conClinicas([filaClinica()], vistas)).request(
      '/v1/clinicas?q=san%20rafael&municipio=Leticia',
    );
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.fechaCorte).toBe('2026-03-12');
    expect(body.urlReps).toBe(URL_REPS);
    expect(body.resultados).toEqual([armarClinica(filaClinica())]);
    expect(vistas).toEqual([{ tipo: 'nombre', palabras: ['SAN', 'RAFAEL'], municipio: 'LETICIA' }]);
  });

  it('answers an empty list when nothing matches', async () => {
    const res = await appWith(conClinicas([])).request('/v1/clinicas?q=hospital');
    expect(res.status).toBe(200);
    expect((await res.json()).resultados).toEqual([]);
  });

  it('rejects a bad query with 400 q_invalida', async () => {
    const res = await appWith(conClinicas([])).request('/v1/clinicas?q=ab');
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
  });

  it('answers 503 clinicas_unavailable before the first import or when the database fails', async () => {
    const vacia = await appWith(sinClinicas).request('/v1/clinicas?q=hospital');
    expect(vacia.status).toBe(503);
    expect(await vacia.json()).toEqual({ error: 'clinicas_unavailable' });
    const rota = await appWith({
      buscar: async () => {
        throw new Error('down');
      },
      sede: async () => null,
    }).request('/v1/clinicas?q=hospital');
    expect(rota.status).toBe(503);
  });
});

describe('GET /v1/clinicas phone and pin', () => {
  it('serves the phone and the pin in the list and in one site', async () => {
    const fila = filaClinica({ t_lefonosede: '6016911477', latitud: 4.6686, longitud: -74.0565 });
    const esperado = { telefono: '6016911477', latitud: 4.6686, longitud: -74.0565 };
    const lista = await appWith(conClinicas([fila])).request('/v1/clinicas?q=hospital');
    expect((await lista.json()).resultados[0]).toMatchObject(esperado);
    const una = await appWith(conClinicas([fila])).request('/v1/clinicas/910010001901');
    expect((await una.json()).clinica).toMatchObject(esperado);
  });
});

describe('GET /v1/clinicas/:id', () => {
  it('answers one site by its REPS code', async () => {
    const vistas: (ConsultaClinicas | string)[] = [];
    const res = await appWith(conClinicas([filaClinica()], vistas)).request(
      '/v1/clinicas/910010001901',
    );
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      fechaCorte: '2026-03-12',
      urlReps: URL_REPS,
      clinica: armarClinica(filaClinica()),
    });
    expect(vistas).toEqual(['910010001901']);
  });

  it('answers 404 clinica_no_encontrada for a code not in the REPS', async () => {
    const res = await appWith(conClinicas([])).request('/v1/clinicas/910010001999');
    expect(res.status).toBe(404);
    expect(await res.json()).toEqual({ error: 'clinica_no_encontrada' });
  });

  it('rejects a malformed code with 400 q_invalida', async () => {
    const res = await appWith(conClinicas([])).request('/v1/clinicas/12ab');
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: 'q_invalida' });
  });

  it('answers 503 clinicas_unavailable before the first import', async () => {
    const res = await appWith(sinClinicas).request('/v1/clinicas/910010001901');
    expect(res.status).toBe(503);
    expect(await res.json()).toEqual({ error: 'clinicas_unavailable' });
  });
});
