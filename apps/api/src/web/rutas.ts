import type { Context, Hono } from 'hono';
import { html } from 'hono/html';
import type { ContentfulStatusCode } from 'hono/utils/http-status';
import { parseConsulta } from '../empresas/consulta.js';
import type { EmpresasDeps } from '../empresas/types.js';
import { armarFicha } from '../empresas/veredicto.js';
import { ipCliente, limiteAnonimo } from '../llaves/anonimos.js';
import { parseConsultaObras } from '../obras/consulta.js';
import { armarObra } from '../obras/obra.js';
import type { ObrasDeps } from '../obras/types.js';
import { PlataOcupada } from '../plata/cache.js';
import { parseConsultaPlata } from '../plata/consulta.js';
import { armarPlata } from '../plata/plata.js';
import type { ConsultaPlata, DatosPlata } from '../plata/types.js';
import type { PreciosDeps } from '../precios/types.js';
import type { WebConfig } from './config.js';
import { assetLinks, rutaPlata } from './enlaces.js';
import { diaValido } from './formato.js';
import {
  paginaEmpresa,
  paginaError,
  paginaInicio,
  paginaObra,
  paginaPlata,
  paginaPrecios,
} from './paginas.js';
import { documento, type Pagina } from './plantilla.js';
import { paginaPrivacidad } from './privacidad.js';
import { ESTATICOS, MANIFEST, SERVICE_WORKER } from './pwa.js';

export type WebDeps = {
  web: WebConfig;
  empresas: EmpresasDeps;
  obras: ObrasDeps;
  resumirPlata: (consulta: ConsultaPlata) => Promise<DatosPlata | null>;
  precios: PreciosDeps;
  now: () => Date;
  anonimosPorMinuto?: number;
};

const PAGINAS_CON_DATOS = ['/ver/obra/*', '/ver/empresa/*', '/ver/precios/*', '/ver/plata/*'];

const NIT_EMPRESA = /^[89]\d{8}$/;
const ANIO = /^\d{4}$/;

const SEGURIDAD: Record<string, string> = {
  'Content-Security-Policy':
    "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'X-Frame-Options': 'DENY',
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
};

const NO_ENCONTRADA = () =>
  paginaError(
    'No encontramos esta página',
    'Puede que el enlace esté incompleto o que esos datos ya no estén publicados.',
  );

const SIN_DATOS = () =>
  paginaError(
    'No pudimos traer los datos',
    'Tenemos un problema para leer los datos públicos. Intenta de nuevo en unos minutos.',
  );

export function registrarWeb(app: Hono, deps: WebDeps) {
  const { web } = deps;
  const responder = (c: Context, pagina: Pagina, status: ContentfulStatusCode = 200) =>
    c.html(documento(pagina, web), status, {
      'Cache-Control': status === 200 ? 'public, max-age=300' : 'no-store',
    });

  app.get('/.well-known/assetlinks.json', (c) => c.json(assetLinks(web)));

  app.use('/ver/*', async (c, next) => {
    await next();
    for (const [nombre, valor] of Object.entries(SEGURIDAD)) c.header(nombre, valor);
  });

  const limite = limiteAnonimo(deps.anonimosPorMinuto);
  for (const ruta of PAGINAS_CON_DATOS) {
    app.use(ruta, async (c, next) => {
      const espera = limite(ipCliente(c), deps.now().getTime());
      if (espera === 0) return next();
      c.header('Retry-After', String(Math.max(1, Math.ceil(espera / 1000))));
      return responder(
        c,
        paginaError(
          'Hay muchas consultas desde tu conexión',
          'Espera un minuto y vuelve a abrir el enlace.',
        ),
        429,
      );
    });
  }

  app.get('/privacidad', (c) => {
    for (const [nombre, valor] of Object.entries(SEGURIDAD)) c.header(nombre, valor);
    return responder(c, paginaPrivacidad());
  });

  app.get('/ver', (c) => c.redirect('/ver/', 301));
  app.get('/ver/', (c) => responder(c, paginaInicio()));

  app.get('/ver/manifest.webmanifest', (c) =>
    c.body(JSON.stringify(MANIFEST), 200, {
      'Content-Type': 'application/manifest+json; charset=utf-8',
    }),
  );

  app.get('/ver/sw.js', (c) =>
    c.body(SERVICE_WORKER, 200, {
      'Content-Type': 'text/javascript; charset=utf-8',
      'Cache-Control': 'no-cache',
      'Service-Worker-Allowed': '/ver/',
    }),
  );

  for (const [nombre, archivo] of Object.entries(ESTATICOS)) {
    app.get(`/ver/${nombre}`, (c) =>
      c.body(new Uint8Array(archivo.cuerpo), 200, {
        'Content-Type': archivo.tipo,
        'Cache-Control': 'public, max-age=86400',
      }),
    );
  }

  app.get('/ver/obra/:id', async (c) => {
    const consulta = parseConsultaObras({ ids: c.req.param('id') });
    if (consulta?.tipo !== 'ids' || consulta.ids.length !== 1) {
      return responder(c, NO_ENCONTRADA(), 404);
    }
    const filas = await deps.obras.buscar(consulta).catch(() => null);
    if (!filas) return responder(c, SIN_DATOS(), 503);
    const obra = filas.map(armarObra).find((o) => o?.id === consulta.ids[0]);
    return obra ? responder(c, paginaObra(obra)) : responder(c, NO_ENCONTRADA(), 404);
  });

  app.get('/ver/empresa/:nit', async (c) => {
    const consulta = parseConsulta(c.req.param('nit'));
    if (consulta?.tipo !== 'nit' || !NIT_EMPRESA.test(consulta.nit)) {
      return responder(c, NO_ENCONTRADA(), 404);
    }
    const ficha = await deps.empresas.ficha(consulta.nit).catch(() => null);
    if (!ficha) return responder(c, SIN_DATOS(), 503);
    const resultado = armarFicha(consulta.nit, ficha, deps.now().getUTCFullYear());
    return responder(c, paginaEmpresa(consulta.nit, resultado));
  });

  app.get('/ver/precios/:fecha', async (c) => {
    const fecha = diaValido(c.req.param('fecha'));
    if (!fecha) return responder(c, NO_ENCONTRADA(), 404);
    const boletin = await deps.precios.boletin(fecha).catch(() => undefined);
    if (boletin === undefined) return responder(c, SIN_DATOS(), 503);
    if (!boletin || boletin.fecha !== fecha) {
      return responder(
        c,
        paginaError(
          'No hay boletín de ese día',
          'Corabastos no publica boletín los fines de semana ni los festivos. Ese día vale el precio del día anterior.',
        ),
        404,
      );
    }
    return responder(c, paginaPrecios(boletin));
  });

  app.get('/ver/plata/:ciudad/:anio', async (c) => {
    const ciudad = c.req.param('ciudad');
    const anio = c.req.param('anio');
    const ahora = deps.now();
    const consulta = parseConsultaPlata({ ciudad, anio }, ahora);
    if (!consulta) {
      const actual = parseConsultaPlata({ ciudad }, ahora);
      if (!actual || !ANIO.test(anio)) return responder(c, NO_ENCONTRADA(), 404);
      return responder(
        c,
        paginaError(
          `No tenemos ${anio}`,
          'Mirador muestra este año y el anterior.',
          html`<p><a href="${rutaPlata(ciudad, actual.anio)}">Ver ${actual.anio}</a></p>`,
        ),
        404,
      );
    }
    const datos = await deps.resumirPlata(consulta).catch((error: unknown) => {
      if (error instanceof PlataOcupada) c.header('Retry-After', String(error.segundos));
      return undefined;
    });
    if (datos === undefined) return responder(c, SIN_DATOS(), 503);
    const { plata } = armarPlata(datos, consulta.anio);
    return plata ? responder(c, paginaPlata(plata)) : responder(c, NO_ENCONTRADA(), 404);
  });

  app.get('/ver/*', (c) => responder(c, NO_ENCONTRADA(), 404));
}
