import { createHash } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { type AppDeps, createApp } from '../app.js';
import type { BusquedaEmpresa, FichaEmpresa } from '../empresas/types.js';
import type { ConsultaObras } from '../obras/types.js';
import type { ConsultaPlata } from '../plata/types.js';
import type { Boletin } from '../precios/types.js';
import { webConfigDe } from '../web/config.js';
import { SHELL } from '../web/pwa.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { conObras, filaObra, sinObras } from './obras-fakes.js';
import { sinParaderos } from './paraderos-fakes.js';
import { conPlata, datosPlata, sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { sinWifi } from './wifi-fakes.js';

const AHORA = new Date('2026-11-30T12:00:00Z');
const BASE = 'https://mirador.example';

function appWith(parcial: Partial<AppDeps> = {}) {
  return createApp({
    version: 't',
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
    now: () => AHORA,
    web: webConfigDe({ PUBLIC_BASE_URL: BASE }),
    ...parcial,
  });
}

async function pagina(app: ReturnType<typeof appWith>, ruta: string) {
  const res = await app.request(ruta);
  return { res, body: await res.text() };
}

function intentDe(ruta: string, respaldo: string) {
  return `intent://abrir${ruta}#Intent;scheme=mirador;package=com.cerkya.mirador;S.browser_fallback_url=${encodeURIComponent(respaldo)};end`;
}

const ficha: FichaEmpresa = {
  rues: {
    nit: '900123456',
    dv: '7',
    nombre: 'CREDITOS RAPIDOS SAS',
    ciudad: 'BOGOTA',
    desde: '2015-01-01',
    estado: 'ACTIVA',
    renovado: '2026',
  },
  sfc: null,
  supersolidaria: null,
  seguro: false,
  multas: { total: 2, ultima: '2024-03-01' },
  sic: { total: 0, ultima: null },
};

const boletin: Boletin = {
  fecha: '2026-11-27',
  fuente: 'corabastos-boletin',
  items: [
    {
      producto: 'TOMATE MILANO',
      presentacion: 'KILO',
      cantidad: 1,
      precioExtra: 4500,
      precioPrimera: 4000,
      libraExtra: 2250,
      libraPrimera: 2000,
      variacion: 'baja',
    },
  ],
};

describe('share page of a public work', () => {
  it('renders the facts, the preview card and the button that opens the app', async () => {
    const vistas: ConsultaObras[] = [];
    const app = appWith({ obras: conObras([filaObra()], vistas) });
    const ruta = '/ver/obra/CO1.PCCNTR.1047102';

    const { res, body } = await pagina(app, ruta);

    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('text/html');
    expect(vistas).toEqual([{ tipo: 'ids', ids: ['CO1.PCCNTR.1047102'] }]);
    expect(body).toContain('<html lang="es">');
    expect(body).toContain('MANTENIMIENTO Y REPARACIONES LOCATIVAS DE LAS CORREGIDURIAS');
    expect(body).toContain('ALCALDIA MUNICIPIO DE IBAGUE');
    expect(body).toContain('SIPCO SAS');
    expect(body).toContain('42.299.433');
    expect(body).toContain('El SECOP todavía no muestra pagos');
    expect(body).toContain('26 de julio de 2019');
    expect(body).toContain(`<meta property="og:url" content="${BASE}${ruta}">`);
    expect(body).toContain(`<meta property="og:image" content="${BASE}/ver/icono-512.png">`);
    expect(body).toContain('<meta property="og:title" content="Obra pública en Ibagué">');
    expect(body).toContain('<link rel="manifest" href="/ver/manifest.webmanifest">');
    expect(body).toContain(`href="${intentDe(ruta, `${BASE}${ruta}#instalar`)}"`);
    expect(body).toContain('Abrir en la app');
    expect(body).toContain('id="instalar"');
  });

  it('escapes dataset text in the page and in attributes', async () => {
    const app = appWith({
      obras: conObras([
        filaObra({
          objeto_del_contrato: '<script>alert(1)</script> VIA',
          ciudad: 'Ibagué "centro"',
        }),
      ]),
    });

    const { body } = await pagina(app, '/ver/obra/CO1.PCCNTR.1047102');

    expect(body).not.toContain('<script>alert(1)</script>');
    expect(body).toContain('&lt;script&gt;alert(1)&lt;/script&gt; VIA');
    expect(body).toContain('content="Obra pública en Ibagué &quot;centro&quot;"');
  });

  it('answers a Spanish 404 page for a malformed id without asking the database', async () => {
    const vistas: ConsultaObras[] = [];
    const app = appWith({ obras: conObras([filaObra()], vistas) });

    const { res, body } = await pagina(app, '/ver/obra/1020304050');

    expect(res.status).toBe(404);
    expect(res.headers.get('content-type')).toContain('text/html');
    expect(body).toContain('No encontramos esta página');
    expect(vistas).toEqual([]);
  });

  it('answers 404 when the work is not in the data and 503 when the database fails', async () => {
    const vacia = await pagina(appWith(), '/ver/obra/CO1.PCCNTR.1');
    expect(vacia.res.status).toBe(404);
    expect(vacia.body).toContain('No encontramos esta página');

    const caida = await pagina(
      appWith({
        obras: {
          buscar: async () => {
            throw new Error('down');
          },
        },
      }),
      '/ver/obra/CO1.PCCNTR.1',
    );
    expect(caida.res.status).toBe(503);
    expect(caida.body).toContain('No pudimos traer los datos');
  });

  it('points the fallback to the store when a store link is configured', async () => {
    const app = appWith({
      obras: conObras([filaObra()]),
      web: webConfigDe({
        PUBLIC_BASE_URL: BASE,
        ANDROID_STORE_URL: 'https://play.google.com/store/apps/details?id=com.cerkya.mirador',
      }),
    });
    const ruta = '/ver/obra/CO1.PCCNTR.1047102';

    const { body } = await pagina(app, ruta);

    expect(body).toContain(
      `href="${intentDe(ruta, 'https://play.google.com/store/apps/details?id=com.cerkya.mirador')}"`,
    );
    expect(body).toContain(
      'href="https://play.google.com/store/apps/details?id=com.cerkya.mirador"',
    );
  });
});

describe('share page of a company check', () => {
  it('renders the verdict and every source', async () => {
    const vistas: string[] = [];
    const app = appWith({
      empresas: {
        buscar: async (_q: BusquedaEmpresa) => [],
        ficha: async (nit) => {
          vistas.push(nit);
          return ficha;
        },
      },
    });
    const ruta = '/ver/empresa/900123456';

    const { res, body } = await pagina(app, ruta);

    expect(res.status).toBe(200);
    expect(vistas).toEqual(['900123456']);
    expect(body).toContain('CREDITOS RAPIDOS SAS');
    expect(body).toContain('Existe y está al día, pero no puede recibir tu plata');
    expect(body).toContain('RUES · Cámara de Comercio');
    expect(body).toContain('2 multas registradas, la última en 2024.');
    expect(body).toContain('NIT 900123456-7');
    expect(body).toContain(`href="${intentDe(ruta, `${BASE}${ruta}#instalar`)}"`);
  });

  it('refuses a number that is not a company NIT and never prints it', async () => {
    const vistas: string[] = [];
    const app = appWith({
      empresas: {
        buscar: async () => [],
        ficha: async (nit) => {
          vistas.push(nit);
          return ficha;
        },
      },
    });

    const { res, body } = await pagina(app, '/ver/empresa/1020304050');

    expect(res.status).toBe(404);
    expect(body).not.toContain('1020304050');
    expect(body).not.toContain('102030405');
    expect(vistas).toEqual([]);
  });
});

describe('share page of a price bulletin', () => {
  it('renders the bulletin of the date in the link', async () => {
    const vistas: (string | undefined)[] = [];
    const app = appWith({
      precios: {
        ...sinPrecios,
        boletin: async (fecha) => {
          vistas.push(fecha);
          return boletin;
        },
      },
    });

    const { res, body } = await pagina(app, '/ver/precios/2026-11-27');

    expect(res.status).toBe(200);
    expect(vistas).toEqual(['2026-11-27']);
    expect(body).toContain('27 de noviembre de 2026');
    expect(body).toContain('TOMATE MILANO');
    expect(body).toContain('2.250');
    expect(body).toContain('Bajó');
  });

  it('answers 404 for a bad date or a day with no bulletin', async () => {
    const vistas: (string | undefined)[] = [];
    const app = appWith({
      precios: {
        ...sinPrecios,
        boletin: async (fecha) => {
          vistas.push(fecha);
          return null;
        },
      },
    });

    expect((await pagina(app, '/ver/precios/2026-13-45')).res.status).toBe(404);
    expect((await pagina(app, '/ver/precios/ayer')).res.status).toBe(404);
    expect(vistas).toEqual([]);
    const sinBoletin = await pagina(app, '/ver/precios/2026-11-29');
    expect(sinBoletin.res.status).toBe(404);
    expect(sinBoletin.body).toContain('No hay boletín de ese día');
  });

  it('keeps /v1/precios on the latest bulletin', async () => {
    const vistas: (string | undefined)[] = [];
    const app = appWith({
      precios: {
        ...sinPrecios,
        boletin: async (fecha?: string) => {
          if (fecha !== undefined) vistas.push(fecha);
          return boletin;
        },
      },
    });

    const res = await app.request('/v1/precios');

    expect(await res.json()).toEqual(boletin);
    expect(vistas).toEqual([]);
  });
});

describe('share page of a town summary', () => {
  it('renders the year totals of the town in the link', async () => {
    const vistas: ConsultaPlata[] = [];
    const app = appWith({ plata: conPlata(datosPlata(), vistas) });

    const { res, body } = await pagina(app, `/ver/plata/${encodeURIComponent('Ibagué')}/2026`);

    expect(res.status).toBe(200);
    expect(vistas).toEqual([{ ciudad: 'IBAGUE', anio: 2026 }]);
    expect(body).toContain('La plata de Ibagué en 2026');
    expect(body).toContain('693.709.121.468');
    expect(body).toContain('9.413');
    expect(body).toContain('Prestación de servicios');
    expect(body).toContain('ALCALDIA DE IBAGUE');
    expect(body).toContain('CONSTRUCCION DE LA VIA');
  });

  it('explains which years it shows when the link is too old', async () => {
    const vistas: ConsultaPlata[] = [];
    const app = appWith({ plata: conPlata(datosPlata(), vistas) });

    const { res, body } = await pagina(app, '/ver/plata/Cali/2020');

    expect(res.status).toBe(404);
    expect(body).toContain('Mirador muestra este año y el anterior');
    expect(body).toContain('href="/ver/plata/Cali/2026"');
    expect(vistas).toEqual([]);
  });

  it('answers 404 when the town has no contracts', async () => {
    const { res } = await pagina(appWith({ plata: conPlata(null) }), '/ver/plata/Cali/2026');
    expect(res.status).toBe(404);
  });

  it('shares the /v1/plata cache, so a repeated town asks the database once', async () => {
    const vistas: ConsultaPlata[] = [];
    const app = appWith({ plata: conPlata(datosPlata(), vistas) });

    const primera = await pagina(app, '/ver/plata/Ibague/2026');
    const segunda = await pagina(app, '/ver/plata/Ibague/2026');
    const api = await app.request('/v1/plata?ciudad=Ibague');

    expect(primera.res.status).toBe(200);
    expect(segunda.res.status).toBe(200);
    expect(segunda.body).toBe(primera.body);
    expect(api.status).toBe(200);
    expect(vistas).toEqual([{ ciudad: 'IBAGUE', anio: 2026 }]);
  });
});

describe('load limit on the share pages', () => {
  it('refuses a client IP past its keyless calls a minute with a Spanish page', async () => {
    const vistas: ConsultaObras[] = [];
    const app = appWith({ obras: conObras([filaObra()], vistas), anonimosPorMinuto: 2 });
    const desde = { headers: { 'CF-Connecting-IP': '203.0.113.7' } };
    const ruta = '/ver/obra/CO1.PCCNTR.1047102';

    const uno = await app.request(ruta, desde);
    const dos = await app.request(ruta, desde);
    const tres = await app.request(ruta, desde);
    const otraIp = await app.request(ruta, { headers: { 'CF-Connecting-IP': '203.0.113.8' } });
    const cuerpo = await tres.text();

    expect([uno.status, dos.status, otraIp.status]).toEqual([200, 200, 200]);
    expect(tres.status).toBe(429);
    expect(tres.headers.get('content-type')).toContain('text/html');
    expect(tres.headers.get('retry-after')).toBe('60');
    expect(tres.headers.get('cache-control')).toBe('no-store');
    expect(tres.headers.get('content-security-policy')).toContain("default-src 'self'");
    expect(cuerpo).toContain('Hay muchas consultas desde tu conexión');
    expect(vistas).toHaveLength(3);
  });

  it('never limits the shell, so the installed app and its icons keep loading', async () => {
    const app = appWith({ anonimosPorMinuto: 1 });
    const desde = { headers: { 'CF-Connecting-IP': '203.0.113.7' } };

    await app.request('/ver/obra/CO1.PCCNTR.1', desde);
    const estados = await Promise.all(
      ['/ver/', '/ver/manifest.webmanifest', '/ver/sw.js', '/.well-known/assetlinks.json'].map(
        async (ruta) => (await app.request(ruta, desde)).status,
      ),
    );

    expect(estados).toEqual([200, 200, 200, 200]);
  });
});

describe('installable web app', () => {
  it('serves a manifest scoped to the share pages', async () => {
    const res = await appWith().request('/ver/manifest.webmanifest');

    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('application/manifest+json');
    expect(await res.json()).toEqual({
      name: 'Mirador',
      short_name: 'Mirador',
      description: 'Datos públicos de Colombia, fáciles de leer.',
      lang: 'es',
      start_url: '/ver/',
      scope: '/ver/',
      display: 'standalone',
      background_color: '#FFFFFF',
      theme_color: '#081B3A',
      icons: [
        { src: '/ver/icono-192.png', sizes: '192x192', type: 'image/png' },
        { src: '/ver/icono-512.png', sizes: '512x512', type: 'image/png' },
      ],
    });
  });

  it('serves the icons, the styles and the start page', async () => {
    const app = appWith();
    for (const ruta of ['/ver/icono-192.png', '/ver/icono-512.png']) {
      const res = await app.request(ruta);
      expect(res.status).toBe(200);
      expect(res.headers.get('content-type')).toBe('image/png');
      expect((await res.arrayBuffer()).byteLength).toBeGreaterThan(1000);
    }
    const css = await app.request('/ver/estilos.css');
    expect(css.headers.get('content-type')).toContain('text/css');
    const inicio = await pagina(app, '/ver/');
    expect(inicio.res.status).toBe(200);
    expect(inicio.body).toContain('Mirador');
  });

  it('caches only the shell in the service worker', async () => {
    const res = await appWith().request('/ver/sw.js');

    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('javascript');
    expect(res.headers.get('service-worker-allowed')).toBe('/ver/');
    expect(SHELL).toEqual([
      '/ver/',
      '/ver/estilos.css',
      '/ver/app.js',
      '/ver/icono-192.png',
      '/ver/icono-512.png',
    ]);
    expect(await res.text()).toContain(JSON.stringify(SHELL));
  });

  it('names the shell cache after the served files, so a changed file replaces the old cache', async () => {
    const app = appWith();
    const hash = createHash('sha256');
    for (const ruta of SHELL.filter((r) => r !== '/ver/')) {
      hash.update(new Uint8Array(await (await app.request(ruta)).arrayBuffer()));
    }
    const sw = await (await app.request('/ver/sw.js')).text();
    expect(sw).toContain(`const CACHE = 'mirador-ver-${hash.digest('hex').slice(0, 12)}';`);
  });

  it('registers the service worker from a script file, never inline', async () => {
    const app = appWith();
    const js = await app.request('/ver/app.js');
    expect(js.headers.get('content-type')).toContain('javascript');
    expect(await js.text()).toContain("register('/ver/sw.js', { scope: '/ver/' })");
    const { res, body } = await pagina(app, '/ver/');
    expect(body).toContain('<script src="/ver/app.js" defer></script>');
    expect(body).not.toMatch(/<script>/);
    const csp = res.headers.get('content-security-policy') ?? '';
    expect(csp).toContain("script-src 'self'");
    expect(csp).toContain("frame-ancestors 'none'");
    expect(res.headers.get('x-content-type-options')).toBe('nosniff');
  });
});

describe('"Abrir en la app" outside Android', () => {
  async function botonEn(agente: string) {
    const app = appWith({ obras: conObras([filaObra()]) });
    const ruta = '/ver/obra/CO1.PCCNTR.1047102';
    const { body } = await pagina(app, ruta);
    const script = await (await app.request('/ver/app.js')).text();
    const href = /<a class="boton" href="([^"]+)" data-app="([^"]+)"/.exec(body);
    const boton = {
      href: href?.[1]?.replaceAll('&amp;', '&') ?? '',
      dataset: { app: href?.[2] ?? '' },
    };
    const navegador = { userAgent: agente };
    const documento = {
      querySelectorAll: (selector: string) => (selector === 'a[data-app]' ? [boton] : []),
    };
    new Function('navigator', 'document', script)(navegador, documento);
    return { boton, ruta };
  }

  it('keeps the Android intent on Android', async () => {
    const { boton, ruta } = await botonEn('Mozilla/5.0 (Linux; Android 14; SM-A146M)');
    expect(boton.href).toBe(intentDe(ruta, `${BASE}${ruta}#instalar`));
  });

  it('opens the mirador:// link on an iPhone', async () => {
    const { boton, ruta } = await botonEn('Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)');
    expect(boton.dataset.app).toBe(`mirador://abrir${ruta}`);
    expect(boton.href).toBe(`mirador://abrir${ruta}`);
  });

  it('points to the install hint on a computer', async () => {
    const { boton } = await botonEn('Mozilla/5.0 (X11; Linux x86_64) Firefox/140.0');
    expect(boton.href).toBe('#instalar');
  });
});

describe('Android App Links', () => {
  it('lists the configured signing certificates for the Mirador package', async () => {
    const app = appWith({
      web: webConfigDe({ PUBLIC_BASE_URL: BASE, ANDROID_CERT_SHA256: ' AA:BB , CC:DD ' }),
    });

    const res = await app.request('/.well-known/assetlinks.json');

    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('application/json');
    expect(await res.json()).toEqual([
      {
        relation: ['delegate_permission/common.handle_all_urls'],
        target: {
          namespace: 'android_app',
          package_name: 'com.cerkya.mirador',
          sha256_cert_fingerprints: ['AA:BB', 'CC:DD'],
        },
      },
    ]);
  });

  it('serves an empty list until a certificate is configured', async () => {
    const res = await appWith({ web: webConfigDe({}) }).request('/.well-known/assetlinks.json');
    expect(await res.json()).toEqual([]);
  });
});

describe('config and unknown paths', () => {
  it('defaults the public host to the deployed API', () => {
    expect(webConfigDe({})).toEqual({
      baseUrl: 'https://api-mirador.cerkya.com',
      androidSha256: [],
      tiendaUrl: null,
    });
    expect(webConfigDe({ PUBLIC_BASE_URL: 'https://x.example/' }).baseUrl).toBe(
      'https://x.example',
    );
  });

  it('keeps the JSON 404 outside the share pages and an HTML one inside', async () => {
    const app = appWith();
    const fuera = await app.request('/nada');
    expect(fuera.status).toBe(404);
    expect(await fuera.json()).toEqual({ error: 'not_found' });
    const dentro = await pagina(app, '/ver/nada');
    expect(dentro.res.status).toBe(404);
    expect(dentro.body).toContain('No encontramos esta página');
  });
});
