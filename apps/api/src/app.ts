import { Hono } from 'hono';
import { secureHeaders } from 'hono/secure-headers';
import { mesBogota } from './activas/mes.js';
import type { ActivasDeps } from './activas/types.js';
import { createFuenteAire } from './aire/fuente.js';
import type { AireDeps } from './aire/types.js';
import { createCatalogoCiclorrutas } from './ciclorrutas/red.js';
import type { CiclorrutasDeps } from './ciclorrutas/types.js';
import { armarClinica, fechaCorte, URL_REPS } from './clinicas/clinica.js';
import { CODIGO_SEDE, parseConsultaClinicas } from './clinicas/consulta.js';
import type { Clinica, ClinicasDeps } from './clinicas/types.js';
import type { LastRun } from './db/import-runs.js';
import { createFuenteDinero } from './dinero/fuente.js';
import type { DineroDeps } from './dinero/types.js';
import { parseConsulta } from './empresas/consulta.js';
import type { EmpresasDeps } from './empresas/types.js';
import { armarFicha } from './empresas/veredicto.js';
import { responderGzip } from './http/gzip-json.js';
import {
  ACTIVAS_POR_MINUTO_PREDETERMINADO,
  RUTAS_POR_MINUTO_PREDETERMINADO,
} from './llaves/limites.js';
import { exigirLlaveSiLlega, limiteSinLlave } from './llaves/middleware.js';
import { paginaDesarrolladores } from './llaves/portal.js';
import { type LlavesDeps, sinLlaves } from './llaves/types.js';
import { createCatalogoLugares } from './lugares/catalogo.js';
import type { LugaresDeps } from './lugares/types.js';
import { createCatalogo } from './medicamentos/catalogo.js';
import type { MedicamentosDeps } from './medicamentos/types.js';
import { parseConsultaObras } from './obras/consulta.js';
import { armarObra } from './obras/obra.js';
import type { Obra, ObrasDeps } from './obras/types.js';
import type { OtpClient } from './otp/client.js';
import { createBuses } from './paraderos/buses.js';
import { createCatalogoParaderos } from './paraderos/catalogo.js';
import { createIndiceParaderos } from './paraderos/indice.js';
import { createLlegadas } from './paraderos/llegadas.js';
import { createNovedades } from './paraderos/novedades.js';
import { createSalidas } from './paraderos/salidas.js';
import type { ParaderosDeps } from './paraderos/types.js';
import {
  CONJUNTOS_PICO_Y_PLACA,
  type ConjuntoPicoYPlaca,
  ciudadesDe,
  conjuntoDe,
} from './pico-y-placa/ciudades.js';
import { PICO_Y_PLACA } from './pico-y-placa/reglas.js';
import { createCachePlata, PlataOcupada } from './plata/cache.js';
import { parseConsultaPlata } from './plata/consulta.js';
import { armarPlata } from './plata/plata.js';
import type { PlataDeps } from './plata/types.js';
import type { PreciosDeps } from './precios/types.js';
import { CATALOG } from './sources/catalog.js';
import { createRutas, RutasOcupadas } from './viajes/rutas.js';
import { type WebConfig, webConfigDe } from './web/config.js';
import { registrarWeb } from './web/rutas.js';
import { createCatalogoWifi } from './wifi/catalogo.js';
import type { WifiDeps } from './wifi/types.js';

const RMCAB = CATALOG.find((s) => s.id === 'rmcab-aire');
if (!RMCAB) throw new Error('rmcab-aire missing from the catalog');
const FUENTE_AIRE = { nombre: RMCAB.nombre, entidad: RMCAB.entidad, url: RMCAB.url };

function fuenteDe(id: string) {
  const fuente = CATALOG.find((s) => s.id === id);
  if (!fuente) throw new Error(`${id} missing from the catalog`);
  return { nombre: fuente.nombre, url: fuente.url };
}
const FUENTE_TRM = fuenteDe('superfinanciera-32sa-8pi3');
const FUENTE_TASAS = fuenteDe('superfinanciera-pare-7x5i');

const FUENTE_SIPSA = 'dane-sipsa';
const MUNICIPIO_DIVIPOLA = /^\d{5}$/;
const CACHE_UN_DIA = 'public, max-age=86400';

export type AppDeps = {
  version: string;
  checkDb: () => Promise<boolean>;
  latestRuns: () => Promise<Map<string, LastRun>>;
  aire: AireDeps;
  clinicas: ClinicasDeps;
  dinero?: DineroDeps;
  empresas: EmpresasDeps;
  medicamentos: MedicamentosDeps;
  obras: ObrasDeps;
  paraderos: ParaderosDeps;
  otp?: OtpClient;
  plata: PlataDeps;
  precios: PreciosDeps;
  wifi: WifiDeps;
  lugares?: LugaresDeps;
  ciclorrutas?: CiclorrutasDeps;
  activas: ActivasDeps;
  picoYPlaca?: readonly ConjuntoPicoYPlaca[];
  llaves?: LlavesDeps;
  contactoDesarrolladores?: string;
  anonimosPorMinuto?: number;
  paraderosEnVivoPorMinuto?: number;
  tokenInterno?: string;
  now?: () => Date;
  web?: WebConfig;
};

export function createApp({
  version,
  checkDb,
  latestRuns,
  aire,
  clinicas,
  dinero,
  empresas,
  medicamentos,
  obras,
  paraderos,
  otp,
  plata,
  precios,
  wifi,
  lugares,
  ciclorrutas,
  activas,
  picoYPlaca = CONJUNTOS_PICO_Y_PLACA,
  llaves = sinLlaves,
  contactoDesarrolladores,
  anonimosPorMinuto,
  paraderosEnVivoPorMinuto,
  tokenInterno,
  now = () => new Date(),
  web = webConfigDe({}),
}: AppDeps) {
  const app = new Hono();
  const catalogo = createCatalogo(medicamentos);
  const catalogoParaderos = createCatalogoParaderos(paraderos);
  const indiceParaderos = createIndiceParaderos(paraderos);
  const salidasParadero = createSalidas({ indice: indiceParaderos, otp }, now);
  const llegadasParadero = createLlegadas({ indice: indiceParaderos, otp }, now);
  const novedadesParadero = createNovedades({ indice: indiceParaderos, otp }, now);
  const busesParadero = createBuses({ indice: indiceParaderos, otp }, now);
  const planearRutas = createRutas({ indice: indiceParaderos, otp }, now);
  const catalogoWifi = createCatalogoWifi(wifi);
  const catalogoLugares = lugares ? createCatalogoLugares(lugares) : async () => null;
  const catalogoCiclorrutas = ciclorrutas
    ? createCatalogoCiclorrutas(ciclorrutas)
    : async () => null;
  const fuenteAire = createFuenteAire(aire, now);
  const fuenteDinero = dinero ? createFuenteDinero(dinero, now) : async () => null;
  const exigir = exigirLlaveSiLlega(
    llaves,
    now,
    anonimosPorMinuto,
    tokenInterno,
    paraderosEnVivoPorMinuto,
  );
  const resumirPlata = createCachePlata(plata);

  app.get('/healthz', async (c) => {
    const up = await checkDb().catch(() => false);
    return c.json(
      { status: up ? 'ok' : 'degraded', db: up ? 'up' : 'down', version },
      up ? 200 : 503,
    );
  });

  app.get(
    '/desarrolladores',
    secureHeaders({
      contentSecurityPolicy: {
        defaultSrc: ["'none'"],
        styleSrc: ["'unsafe-inline'"],
        frameAncestors: ["'none'"],
      },
    }),
    (c) => c.html(paginaDesarrolladores(contactoDesarrolladores)),
  );

  app.use('/v1/*', exigir);

  app.get('/v1', (c) => c.json({ name: 'mirador', version }));

  app.get('/v1/fuentes', async (c) => {
    const runs = await latestRuns().catch(() => null);
    if (!runs) return c.json({ error: 'fuentes_unavailable' }, 503);
    const fuentes = CATALOG.map((s) => {
      const run = runs.get(s.id);
      return {
        ...s,
        ultimaImportacion: run ? run.finishedAt.toISOString() : null,
        filas: run ? run.rows : null,
      };
    });
    return c.json({ fuentes });
  });

  app.get('/v1/aire', async (c) => {
    const estaciones = await fuenteAire().catch(() => null);
    if (!estaciones) return c.json({ error: 'aire_unavailable' }, 503);
    c.header('Cache-Control', 'public, max-age=600');
    return c.json({
      fuente: FUENTE_AIRE,
      contaminante: 'PM2.5',
      periodo: 'ultima-hora',
      estaciones,
    });
  });

  app.get('/v1/ciclorrutas', async (c) => {
    const entrada = await catalogoCiclorrutas().catch(() => null);
    if (!entrada) return c.json({ error: 'ciclorrutas_unavailable' }, 503);
    return responderGzip(c, entrada);
  });

  app.get('/v1/clinicas', async (c) => {
    const consulta = parseConsultaClinicas(c.req.query());
    if (!consulta) return c.json({ error: 'q_invalida' }, 400);
    const datos = await clinicas.buscar(consulta).catch(() => null);
    if (!datos) return c.json({ error: 'clinicas_unavailable' }, 503);
    const resultados = datos.filas.map(armarClinica).filter((x): x is Clinica => x !== null);
    return c.json({ fechaCorte: fechaCorte(datos.corte), urlReps: URL_REPS, resultados });
  });

  app.get('/v1/clinicas/:id', async (c) => {
    const id = c.req.param('id');
    if (!CODIGO_SEDE.test(id)) return c.json({ error: 'q_invalida' }, 400);
    const datos = await clinicas.sede(id).catch(() => null);
    if (!datos) return c.json({ error: 'clinicas_unavailable' }, 503);
    const clinica = datos.filas.map(armarClinica).find((x) => x !== null);
    if (!clinica) return c.json({ error: 'clinica_no_encontrada' }, 404);
    return c.json({ fechaCorte: fechaCorte(datos.corte), urlReps: URL_REPS, clinica });
  });

  app.get('/v1/dinero', async (c) => {
    const datos = await fuenteDinero().catch(() => null);
    if (!datos) return c.json({ error: 'fuente_no_disponible' }, 503);
    c.header('Cache-Control', 'public, max-age=1800');
    return c.json({
      revisado: datos.revisado,
      trm: datos.trm && { ...datos.trm, fuente: FUENTE_TRM },
      tasas: datos.tasas && {
        resolucion: datos.tasas.resolucion,
        vigenciaDesde: datos.tasas.vigenciaDesde,
        vigenciaHasta: datos.tasas.vigenciaHasta,
        fuente: FUENTE_TASAS,
        modalidades: datos.tasas.modalidades,
      },
    });
  });

  app.get('/v1/empresas', async (c) => {
    const consulta = parseConsulta(c.req.query('q'));
    if (!consulta) return c.json({ error: 'q_invalida' }, 400);
    const resultados = await empresas.buscar(consulta).catch(() => null);
    if (!resultados) return c.json({ error: 'empresas_unavailable' }, 503);
    return c.json({ resultados });
  });

  app.get('/v1/empresas/:nit', async (c) => {
    const consulta = parseConsulta(c.req.param('nit'));
    if (consulta?.tipo !== 'nit') return c.json({ error: 'q_invalida' }, 400);
    const ficha = await empresas.ficha(consulta.nit).catch(() => null);
    if (!ficha) return c.json({ error: 'empresas_unavailable' }, 503);
    return c.json(armarFicha(consulta.nit, ficha, now().getUTCFullYear()));
  });

  app.get('/v1/medicamentos/catalogo', async (c) => {
    const entrada = await catalogo().catch(() => null);
    if (!entrada) return c.json({ error: 'medicamentos_unavailable' }, 503);
    return responderGzip(c, entrada);
  });

  app.get('/v1/obras', async (c) => {
    const consulta = parseConsultaObras(c.req.query());
    if (!consulta) return c.json({ error: 'q_invalida' }, 400);
    const filas = await obras.buscar(consulta).catch(() => null);
    if (!filas) return c.json({ error: 'obras_unavailable' }, 503);
    const resultados = filas.map(armarObra).filter((o): o is Obra => o !== null);
    return c.json({ resultados });
  });

  app.get('/v1/paraderos', async (c) => {
    const entrada = await catalogoParaderos().catch(() => null);
    if (!entrada) return c.json({ error: 'paraderos_unavailable' }, 503);
    return responderGzip(c, entrada);
  });

  app.get('/v1/paraderos/:id/salidas', async (c) => {
    const salidas = await salidasParadero(c.req.param('id')).then(
      (s) => s ?? ('desconocido' as const),
      () => null,
    );
    if (salidas === null) return c.json({ error: 'salidas_unavailable' }, 503);
    if (salidas === 'desconocido') return c.json({ error: 'paradero_no_encontrado' }, 404);
    return c.json(salidas);
  });

  app.get('/v1/paraderos/:id/llegadas', async (c) => {
    const llegadas = await llegadasParadero(c.req.param('id')).then(
      (l) => l ?? ('desconocido' as const),
      () => null,
    );
    if (llegadas === null) return c.json({ error: 'llegadas_unavailable' }, 503);
    if (llegadas === 'desconocido') return c.json({ error: 'paradero_no_encontrado' }, 404);
    c.header('Cache-Control', 'public, max-age=20');
    return c.json(llegadas);
  });

  app.get('/v1/paraderos/:id/novedades', async (c) => {
    const novedades = await novedadesParadero(c.req.param('id')).then(
      (n) => n ?? ('desconocido' as const),
      () => null,
    );
    if (novedades === null) return c.json({ error: 'novedades_unavailable' }, 503);
    if (novedades === 'desconocido') return c.json({ error: 'paradero_no_encontrado' }, 404);
    c.header('Cache-Control', 'public, max-age=60');
    return c.json(novedades);
  });

  app.get('/v1/paraderos/:id/buses', async (c) => {
    const ruta = c.req.query('ruta')?.trim();
    if (!ruta) return c.json({ error: 'ruta_invalida' }, 400);
    const buses = await busesParadero(c.req.param('id'), ruta).then(
      (b) => b ?? ('desconocido' as const),
      () => null,
    );
    if (buses === null) return c.json({ error: 'buses_unavailable' }, 503);
    if (buses === 'desconocido') return c.json({ error: 'paradero_no_encontrado' }, 404);
    c.header('Cache-Control', 'public, max-age=20');
    return c.json(buses);
  });

  app.get('/v1/pico-y-placa', (c) => {
    const municipio = c.req.query('municipio');
    if (municipio !== undefined && !MUNICIPIO_DIVIPOLA.test(municipio))
      return c.json({ error: 'municipio_invalido' }, 400);
    const conjunto = municipio === undefined ? PICO_Y_PLACA : conjuntoDe(picoYPlaca, municipio);
    if (!conjunto) return c.json({ error: 'sin_datos' }, 404);
    c.header('Cache-Control', CACHE_UN_DIA);
    return c.json(conjunto);
  });

  app.get('/v1/pico-y-placa/ciudades', (c) => {
    c.header('Cache-Control', CACHE_UN_DIA);
    return c.json({ ciudades: ciudadesDe(picoYPlaca) });
  });

  app.get('/v1/plata', async (c) => {
    const consulta = parseConsultaPlata(c.req.query(), now());
    if (!consulta) return c.json({ error: 'q_invalida' }, 400);
    const datos = await resumirPlata(consulta).catch((error: unknown) => {
      if (error instanceof PlataOcupada) c.header('Retry-After', String(error.segundos));
      return undefined;
    });
    if (datos === undefined) return c.json({ error: 'plata_unavailable' }, 503);
    return c.json(armarPlata(datos, consulta.anio));
  });

  app.get('/v1/precios', async (c) => {
    const boletin = await precios.boletin(undefined, { historia: true }).catch(() => undefined);
    if (boletin === undefined) return c.json({ error: 'precios_unavailable' }, 503);
    return c.json(boletin ?? { fecha: null, fuente: 'corabastos-boletin', items: [] });
  });

  app.get('/v1/precios/sipsa/mercados', async (c) => {
    const mercados = await precios.mercadosSipsa().catch(() => undefined);
    if (mercados === undefined) return c.json({ error: 'precios_unavailable' }, 503);
    return c.json({ fuente: FUENTE_SIPSA, mercados });
  });

  app.get('/v1/precios/sipsa', async (c) => {
    const municipio = c.req.query('municipio');
    if (!municipio || !MUNICIPIO_DIVIPOLA.test(municipio))
      return c.json({ error: 'municipio_invalido' }, 400);
    const sipsa = await precios.sipsa(municipio).catch(() => undefined);
    if (sipsa === undefined) return c.json({ error: 'precios_unavailable' }, 503);
    if (sipsa === null) return c.json({ error: 'sin_mercado' }, 404);
    return c.json({ fuente: FUENTE_SIPSA, ...sipsa });
  });

  app.get('/v1/rutas', limiteSinLlave(RUTAS_POR_MINUTO_PREDETERMINADO, now), async (c) => {
    const desde = c.req.query('desde');
    const hasta = c.req.query('hasta');
    if (!desde || !hasta || desde === hasta) return c.json({ error: 'paraderos_invalidos' }, 400);
    const rutas = await planearRutas(desde, hasta).then(
      (r) => r ?? ('desconocido' as const),
      (error: unknown) => {
        if (error instanceof RutasOcupadas) c.header('Retry-After', String(error.segundos));
        return null;
      },
    );
    if (rutas === null) return c.json({ error: 'rutas_unavailable' }, 503);
    if (rutas === 'desconocido') return c.json({ error: 'paradero_no_encontrado' }, 404);
    return c.json(rutas);
  });

  app.get('/v1/wifi', async (c) => {
    const entrada = await catalogoWifi().catch(() => null);
    if (!entrada) return c.json({ error: 'wifi_unavailable' }, 503);
    return responderGzip(c, entrada);
  });

  app.get('/v1/lugares', async (c) => {
    const entrada = await catalogoLugares().catch(() => null);
    if (!entrada) return c.json({ error: 'lugares_unavailable' }, 503);
    return responderGzip(c, entrada);
  });

  app.post('/v1/activa', limiteSinLlave(ACTIVAS_POR_MINUTO_PREDETERMINADO, now), async (c) => {
    const contada = await activas.contar(mesBogota(now())).then(
      () => true,
      () => false,
    );
    if (!contada) return c.json({ error: 'activas_unavailable' }, 503);
    return c.body(null, 204);
  });

  registrarWeb(app, { web, empresas, obras, resumirPlata, precios, now, anonimosPorMinuto });

  app.notFound((c) => c.json({ error: 'not_found' }, 404));

  return app;
}
