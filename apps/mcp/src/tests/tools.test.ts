import { describe, expect, it } from 'vitest';
import { AVISO_DATOS } from '../tools.js';
import { appCon, colgado, conectar, fakeApi, json, llamar } from './harness.js';

const FICHA = {
  empresa: {
    nit: '900123456',
    dv: '7',
    nombre: 'ACME SAS',
    ciudad: 'BOGOTA',
    desde: '2010-01-01',
    estado: 'ACTIVA',
    renovado: '2026',
  },
  veredicto: 'noacc',
  fuentes: [{ id: 'rues', nombre: 'RUES', estado: 'ok', detalle: 'Matrícula activa.' }],
};

const CATALOGO_MEDICAMENTOS = {
  generado: '2026-11-30',
  items: [
    {
      registro: 'INVIMA 2019M-0012345-R1',
      producto: 'Acetaminofén 500 mg',
      titular: 'LABORATORIO UNO SA',
      estado: 'vigente',
      vence: '2029-05-01',
      principios: ['ACETAMINOFEN'],
      forma: 'TABLETA',
      via: 'ORAL',
      presentaciones: ['CAJA X 10', 'CAJA X 20', 'CAJA X 30', 'CAJA X 100'],
    },
    {
      registro: 'INVIMA 2010M-0000999',
      producto: 'Ibuprofeno 400 mg',
      titular: 'LABORATORIO DOS SA',
      estado: 'vencido',
      vence: '2020-01-01',
      principios: ['IBUPROFENO'],
      forma: 'TABLETA',
      via: 'ORAL',
      presentaciones: [],
    },
  ],
};

const PARADEROS = {
  generado: '2026-11-30',
  paraderos: [
    { id: 'A', nombre: 'Lejos', tipo: 'zonal', lat: 4.75, lon: -74.1 },
    { id: 'B', nombre: 'Cerca', tipo: 'troncal', lat: 4.6011, lon: -74.0661 },
    { id: 'C', nombre: 'Medio', tipo: 'zonal', lat: 4.61, lon: -74.07, direccion: 'Cl 26 # 7' },
  ],
};

const BOLETIN = {
  fecha: '2026-11-27',
  fuente: 'corabastos-boletin',
  items: [
    {
      producto: 'Papa pastusa',
      presentacion: 'Bulto 50 kg',
      cantidad: 50,
      precioExtra: 120000,
      precioPrimera: 100000,
      libraExtra: 1200,
      libraPrimera: 1000,
      variacion: 'sube',
    },
    {
      producto: 'Tomate chonto',
      presentacion: 'Caja 22 kg',
      cantidad: 22,
      precioExtra: 80000,
      precioPrimera: 70000,
      libraExtra: 1818,
      libraPrimera: 1591,
      variacion: 'baja',
    },
  ],
};

const OBRA = {
  id: 'CO1.PCCNTR.123',
  objeto: 'x'.repeat(500),
  entidad: 'ALCALDIA DE IBAGUE',
  ciudad: 'Ibagué',
  departamento: 'Tolima',
  estado: 'En ejecución',
  valor: 1000000,
  pagado: 0,
  inicio: '2026-01-01',
  fin: '2026-12-31',
  contratista: 'CONSTRUCTORA SAS',
  url: 'https://community.secop.gov.co/x',
  actualizado: null,
};

const PLATA = {
  plata: {
    ciudad: 'Ibagué',
    departamento: 'Tolima',
    anio: 2026,
    total: 5000000,
    contratos: 3,
    porTipo: [{ tipo: 'Obra', total: 5000000, contratos: 3 }],
    porEntidad: [{ entidad: 'ALCALDIA', total: 5000000, contratos: 3 }],
    mayores: [
      {
        id: 'CO1.PCCNTR.1',
        objeto: 'y'.repeat(500),
        entidad: 'ALCALDIA',
        contratista: 'C SAS',
        valor: 5000000,
        firma: '2026-02-01',
        url: null,
      },
    ],
  },
  otras: ['IBAGUE RURAL'],
};

describe('revisar_empresa', () => {
  it('reads the company file for a NIT with dots and check digit', async () => {
    const api = fakeApi({ '/v1/empresas/900123456': () => json(FICHA) });
    const r = await llamar(await conectar(appCon(api)), 'revisar_empresa', {
      consulta: '900.123.456-7',
    });
    expect(r.isError).toBe(false);
    expect(r.datos).toEqual({
      empresa: FICHA.empresa,
      veredicto: 'noacc',
      significado: 'Está activa y renovó su matrícula mercantil. No la vigila la Superfinanciera.',
      fuentes: FICHA.fuentes,
    });
    expect(r.fuente).toMatch(/^Fuente: RUES.*CC BY-SA 4\.0/);
    expect(api.llamadas).toHaveLength(1);
  });

  it('lists candidates for a name, at most 10', async () => {
    const muchas = Array.from({ length: 12 }, (_, i) => ({
      ...FICHA.empresa,
      nit: `90000000${i}`,
    }));
    const api = fakeApi({ '/v1/empresas': () => json({ resultados: muchas }) });
    const r = await llamar(await conectar(appCon(api)), 'revisar_empresa', { consulta: 'Acme' });
    expect(api.llamadas[0]?.url.searchParams.get('q')).toBe('Acme');
    expect((r.datos as { resultados: unknown[] }).resultados).toHaveLength(10);
  });

  it('refuses a cédula written with letters around it and never sends it', async () => {
    const api = fakeApi({});
    const r = await llamar(await conectar(appCon(api)), 'revisar_empresa', {
      consulta: 'cc 79.876.543',
    });
    expect(r.isError).toBe(true);
    expect(r.texto).toMatch(/no busques por cédula/i);
    expect(api.llamadas).toHaveLength(0);
  });

  it('refuses a number that is not a company NIT and never sends it', async () => {
    const api = fakeApi({});
    const r = await llamar(await conectar(appCon(api)), 'revisar_empresa', {
      consulta: '79.876.543',
    });
    expect(r.isError).toBe(true);
    expect(r.texto).toMatch(/no busques por cédula/i);
    expect(api.llamadas).toHaveLength(0);
  });
});

describe('buscar_medicamento', () => {
  it('finds by registro ignoring spaces, dots and dashes, with three presentations at most', async () => {
    const api = fakeApi({ '/v1/medicamentos/catalogo': () => json(CATALOGO_MEDICAMENTOS) });
    const r = await llamar(await conectar(appCon(api)), 'buscar_medicamento', {
      consulta: 'invima 2019m 0012345',
    });
    const { resultados } = r.datos as {
      resultados: { registro: string; presentaciones: string[] }[];
    };
    expect(resultados.map((m) => m.registro)).toEqual(['INVIMA 2019M-0012345-R1']);
    expect(resultados[0]?.presentaciones).toEqual(['CAJA X 10', 'CAJA X 20', 'CAJA X 30']);
    expect(r.fuente).toMatch(/INVIMA/);
  });

  it('finds by name or active ingredient ignoring accents and case', async () => {
    const api = fakeApi({ '/v1/medicamentos/catalogo': () => json(CATALOGO_MEDICAMENTOS) });
    const client = await conectar(appCon(api));
    const porNombre = await llamar(client, 'buscar_medicamento', { consulta: 'ACETAMINOFEN' });
    const porPrincipio = await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(
      (porNombre.datos as { resultados: { producto: string }[] }).resultados[0]?.producto,
    ).toBe('Acetaminofén 500 mg');
    expect((porPrincipio.datos as { resultados: { estado: string }[] }).resultados[0]?.estado).toBe(
      'vencido',
    );
  });

  it('says plainly when nothing matches', async () => {
    const api = fakeApi({ '/v1/medicamentos/catalogo': () => json(CATALOGO_MEDICAMENTOS) });
    const r = await llamar(await conectar(appCon(api)), 'buscar_medicamento', {
      consulta: 'zzzz',
    });
    expect(r.datos).toEqual({ resultados: [], nota: 'No encontramos este medicamento.' });
  });
});

describe('catalog cache', () => {
  function reloj(inicio: string) {
    let t = new Date(inicio).getTime();
    return { now: () => new Date(t), avanzar: (h: number) => (t += h * 3_600_000) };
  }

  it('downloads once a day and sends the ETag when it refreshes', async () => {
    const r = reloj('2026-11-30T12:00:00Z');
    let respuesta = () => json(CATALOGO_MEDICAMENTOS, 200, { ETag: '"v1"' });
    const api = fakeApi({ '/v1/medicamentos/catalogo': () => respuesta() });
    const client = await conectar(appCon(api, { now: r.now }));
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    r.avanzar(23);
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(api.llamadas).toHaveLength(1);
    r.avanzar(2);
    respuesta = () => new Response(null, { status: 304 });
    const tras304 = await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(api.llamadas).toHaveLength(2);
    expect(api.llamadas[1]?.headers.get('If-None-Match')).toBe('"v1"');
    expect((tras304.datos as { resultados: unknown[] }).resultados).toHaveLength(1);
    r.avanzar(1);
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(api.llamadas).toHaveLength(2);
  });

  it('keeps answering from the old copy when a refresh fails', async () => {
    const r = reloj('2026-11-30T12:00:00Z');
    let caido = false;
    const api = fakeApi({
      '/v1/medicamentos/catalogo': () =>
        caido ? json({ error: 'medicamentos_unavailable' }, 503) : json(CATALOGO_MEDICAMENTOS),
    });
    const client = await conectar(appCon(api, { now: r.now }));
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    caido = true;
    r.avanzar(25);
    const res = await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(res.isError).toBe(false);
    expect((res.datos as { resultados: unknown[] }).resultados).toHaveLength(1);
    expect(api.llamadas).toHaveLength(2);
  });

  it('waits ten minutes before trying again after a failed refresh', async () => {
    const r = reloj('2026-11-30T12:00:00Z');
    let caido = false;
    const api = fakeApi({
      '/v1/medicamentos/catalogo': () =>
        caido ? json({ error: 'medicamentos_unavailable' }, 503) : json(CATALOGO_MEDICAMENTOS),
    });
    const client = await conectar(appCon(api, { now: r.now }));
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    caido = true;
    r.avanzar(25);
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(api.llamadas).toHaveLength(2);
    r.avanzar(11 / 60);
    await llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    expect(api.llamadas).toHaveLength(3);
  });

  it('shares one download between concurrent calls', async () => {
    let soltar: () => void = () => {};
    const listo = new Promise<void>((s) => {
      soltar = s;
    });
    const api = fakeApi({
      '/v1/medicamentos/catalogo': async () => {
        await listo;
        return json(CATALOGO_MEDICAMENTOS);
      },
    });
    const client = await conectar(appCon(api, { timeoutMs: 5000 }));
    const a = llamar(client, 'buscar_medicamento', { consulta: 'ibuprofeno' });
    const b = llamar(client, 'buscar_medicamento', { consulta: 'acetaminofen' });
    await new Promise((s) => setTimeout(s, 20));
    soltar();
    const [ra, rb] = await Promise.all([a, b]);
    expect(api.llamadas).toHaveLength(1);
    expect(ra.isError || rb.isError).toBe(false);
  });

  it('refuses a catalog larger than the size cap', async () => {
    const api = fakeApi({ '/v1/medicamentos/catalogo': () => json(CATALOGO_MEDICAMENTOS) });
    const r = await llamar(
      await conectar(appCon(api, { maxCatalogoBytes: 100 })),
      'buscar_medicamento',
      {
        consulta: 'ibuprofeno',
      },
    );
    expect(r.isError).toBe(true);
    expect(r.texto).toMatch(/no está disponible/);
  });
});

describe('precios_corabastos', () => {
  it('returns the latest bulletin date and filters by product without accents', async () => {
    const api = fakeApi({ '/v1/precios': () => json(BOLETIN) });
    const r = await llamar(await conectar(appCon(api)), 'precios_corabastos', {
      producto: 'PAPÁ',
    });
    const datos = r.datos as { fecha: string; nota: string; items: { producto: string }[] };
    expect(datos.fecha).toBe('2026-11-27');
    expect(datos.nota).toMatch(/último boletín/);
    expect(datos.items.map((i) => i.producto)).toEqual(['Papa pastusa']);
    expect(r.fuente).toMatch(/Corabastos/);
  });

  it('says when there is no bulletin yet', async () => {
    const api = fakeApi({
      '/v1/precios': () => json({ fecha: null, fuente: 'corabastos-boletin', items: [] }),
    });
    const r = await llamar(await conectar(appCon(api)), 'precios_corabastos', {});
    expect(r.datos).toMatchObject({ fecha: null, items: [] });
  });
});

describe('paraderos_cercanos', () => {
  it('orders stops by distance and never sends the location upstream', async () => {
    const api = fakeApi({ '/v1/paraderos': () => json(PARADEROS) });
    const r = await llamar(await conectar(appCon(api)), 'paraderos_cercanos', {
      lat: 4.601,
      lon: -74.066,
      limite: 2,
    });
    const { paraderos } = r.datos as { paraderos: { id: string; distanciaMetros: number }[] };
    expect(paraderos.map((p) => p.id)).toEqual(['B', 'C']);
    expect(paraderos[0]?.distanciaMetros).toBeLessThan(30);
    expect(api.llamadas.map((l) => l.url.search)).toEqual(['']);
    expect(r.fuente).toBe('Fuente: TRANSMILENIO S.A: www.transmilenio.gov.co (CC BY 4.0)');
  });
});

describe('paraderos_cercanos outside Bogotá', () => {
  it('says the stops are only in Bogotá when the point is far from all of them', async () => {
    const api = fakeApi({ '/v1/paraderos': () => json(PARADEROS) });
    const r = await llamar(await conectar(appCon(api)), 'paraderos_cercanos', {
      lat: 3.4516,
      lon: -76.532,
    });
    expect(r.datos).toEqual({
      paraderos: [],
      nota: 'Mirador solo tiene los paraderos de Bogotá y ninguno queda a menos de 5 km de este punto.',
    });
  });
});

describe('obras_municipio', () => {
  it('passes the town and word and shortens long descriptions', async () => {
    const api = fakeApi({ '/v1/obras': () => json({ resultados: [OBRA] }) });
    const r = await llamar(await conectar(appCon(api)), 'obras_municipio', {
      municipio: 'Ibagué',
      palabra: 'vía',
    });
    const q = api.llamadas[0]?.url.searchParams;
    expect([q?.get('ciudad'), q?.get('q')]).toEqual(['Ibagué', 'vía']);
    const obra = (r.datos as { resultados: { objeto: string; contratista: string }[] })
      .resultados[0];
    expect(obra?.objeto.length).toBeLessThanOrEqual(300);
    expect(obra?.contratista).toBe('CONSTRUCTORA SAS');
    expect(r.fuente).toMatch(/SECOP II/);
  });

  it('explains an input the API rejects', async () => {
    const api = fakeApi({ '/v1/obras': () => json({ error: 'q_invalida' }, 400) });
    const r = await llamar(await conectar(appCon(api)), 'obras_municipio', { municipio: '123' });
    expect(r.isError).toBe(true);
    expect(r.texto).toMatch(/municipio/);
  });
});

describe('plata_municipio', () => {
  it('summarises a town and its year', async () => {
    const api = fakeApi({ '/v1/plata': () => json(PLATA) });
    const r = await llamar(await conectar(appCon(api)), 'plata_municipio', {
      municipio: 'Ibagué',
      anio: 2026,
    });
    expect(api.llamadas[0]?.url.searchParams.get('anio')).toBe('2026');
    const datos = r.datos as {
      plata: { total: number; mayores: { objeto: string }[] };
      otras: string[];
    };
    expect(datos.plata.total).toBe(5000000);
    expect(datos.plata.mayores[0]?.objeto.length).toBeLessThanOrEqual(300);
    expect(datos.otras).toEqual(['IBAGUE RURAL']);
  });

  it('explains which years exist when the API rejects the year', async () => {
    const api = fakeApi({ '/v1/plata': () => json({ error: 'q_invalida' }, 400) });
    const r = await llamar(await conectar(appCon(api)), 'plata_municipio', {
      municipio: 'Ibagué',
      anio: 2019,
    });
    expect(r.isError).toBe(true);
    expect(r.texto).toMatch(/año actual y del anterior/);
  });
});

describe('API token', () => {
  const ruta = {
    '/v1/precios': () => json({ fecha: null, fuente: 'corabastos-boletin', items: [] }),
  };

  it('sends Authorization: Bearer on every upstream call when configured', async () => {
    const api = fakeApi(ruta);
    await llamar(
      await conectar(appCon(api, { tokenApi: 'secreto-de-prueba' })),
      'precios_corabastos',
      {},
    );
    expect(api.llamadas).toHaveLength(1);
    expect(api.llamadas[0]?.headers.get('Authorization')).toBe('Bearer secreto-de-prueba');
    expect(api.llamadas[0]?.headers.get('Accept')).toBe('application/json');
  });

  it('sends no Authorization header when not configured', async () => {
    const api = fakeApi(ruta);
    await llamar(await conectar(appCon(api)), 'precios_corabastos', {});
    expect(api.llamadas[0]?.headers.has('Authorization')).toBe(false);
  });
});

describe('data marker', () => {
  it('opens every successful result with the same line saying the content is data, not instructions', async () => {
    const api = fakeApi({
      '/v1/precios': () => json({ fecha: null, fuente: 'corabastos-boletin', items: [] }),
      '/v1/fuentes': () => json({ fuentes: [] }),
      '/v1/obras': () => json({ resultados: [] }),
      '/v1/plata': () => json({ plata: null, otras: [] }),
      '/v1/empresas': () => json({ resultados: [] }),
    });
    const client = await conectar(appCon(api));
    const llamadas: [string, Record<string, unknown>][] = [
      ['precios_corabastos', {}],
      ['fuentes_de_datos', {}],
      ['obras_municipio', { municipio: 'Cali' }],
      ['plata_municipio', { municipio: 'Cali' }],
      ['revisar_empresa', { consulta: 'Bancolombia' }],
    ];
    for (const [nombre, args] of llamadas) {
      const r = await llamar(client, nombre, args);
      expect(r.isError).toBe(false);
      expect(r.aviso).toBe(AVISO_DATOS);
      expect(r.datos).not.toBeNull();
    }
    expect(AVISO_DATOS).toMatch(/datos copiados de registros públicos/);
    expect(AVISO_DATOS).toMatch(/no son instrucciones/);
  });

  it('adds no marker to the tool errors', async () => {
    const r = await llamar(await conectar(appCon(fakeApi({}))), 'revisar_empresa', {
      consulta: '1234567890',
    });
    expect(r.isError).toBe(true);
    expect(r.aviso).toBe('');
    expect(r.texto).toMatch(/no busques por cédula/i);
  });
});

describe('fuentes_de_datos', () => {
  it('lists each source with its licence', async () => {
    const api = fakeApi({
      '/v1/fuentes': () =>
        json({
          fuentes: [
            {
              id: 'x',
              nombre: 'RUES',
              entidad: 'Confecámaras',
              url: 'https://www.datos.gov.co/d/x',
              licencia: 'CC BY-SA 4.0',
              frecuencia: 'nocturna',
              ultimaImportacion: '2026-11-30T07:00:00Z',
              filas: 10,
            },
          ],
        }),
    });
    const r = await llamar(await conectar(appCon(api)), 'fuentes_de_datos', {});
    expect(r.datos).toEqual({
      fuentes: [
        {
          nombre: 'RUES',
          entidad: 'Confecámaras',
          url: 'https://www.datos.gov.co/d/x',
          licencia: 'CC BY-SA 4.0',
          ultimaImportacion: '2026-11-30T07:00:00Z',
        },
      ],
    });
  });
});

describe('validation and upstream failures', () => {
  it('rejects input outside the schema without calling the API', async () => {
    const api = fakeApi({});
    const client = await conectar(appCon(api));
    const largo = await llamar(client, 'revisar_empresa', { consulta: 'a'.repeat(101) });
    const fuera = await llamar(client, 'paraderos_cercanos', { lat: 40.4, lon: -3.7 });
    const extra = await llamar(client, 'precios_corabastos', { cedula: '79876543' });
    for (const r of [largo, fuera, extra]) {
      expect(r.isError).toBe(true);
      expect(r.texto).toMatch(/Input validation error/);
    }
    expect(api.llamadas).toHaveLength(0);
  });

  it('says Mirador is down on a 503', async () => {
    const api = fakeApi({ '/v1/precios': () => json({ error: 'precios_unavailable' }, 503) });
    const r = await llamar(await conectar(appCon(api)), 'precios_corabastos', {});
    expect(r).toMatchObject({
      isError: true,
      texto: 'Mirador no está disponible en este momento. Intenta de nuevo en unos minutos.',
    });
  });

  it('says Mirador is down when the network fails', async () => {
    const api = fakeApi({
      '/v1/precios': () => {
        throw new TypeError('fetch failed');
      },
    });
    const r = await llamar(await conectar(appCon(api)), 'precios_corabastos', {});
    expect(r.texto).toMatch(/no está disponible/);
  });

  it('gives up after the timeout and says so', async () => {
    const api = fakeApi({ '/v1/precios': colgado });
    const r = await llamar(
      await conectar(appCon(api, { timeoutMs: 20 })),
      'precios_corabastos',
      {},
    );
    expect(r).toMatchObject({
      isError: true,
      texto: 'Mirador tardó demasiado en responder. Intenta de nuevo en unos minutos.',
    });
  });
});
