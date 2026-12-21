import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { createHandler, ROUTES } from './handler.mjs';

const TOKEN = '0123456789abcdef0123456789abcdef';
const CATASTRO = 'https://serviciosgis.catastrobogota.gov.co/arcgis/rest/services';
const IMPORTS = new URL('../../imports/src/imports/', import.meta.url);

/** The first page each Catastro import asks the relay for, as httpx writes it on the wire. */
const FIRST_PAGES = {
  '/catastro/serviciospublicos/conectividad/MapServer/0/query':
    'where=1%3D1&outFields=OBJECTID%2CCONNOMBRE%2CCONDIRECCION%2CLATITUD%2CLONGITUD' +
    '&orderByFields=OBJECTID&returnGeometry=false&resultOffset=0&resultRecordCount=1000&f=json',
  '/catastro/Mapa_Referencia/Mapa_Referencia/MapServer/19/query':
    'where=1%3D1&outFields=OBJECTID%2CRBICODIGO&orderByFields=OBJECTID&returnGeometry=true' +
    '&outSR=4326&resultOffset=0&resultRecordCount=1000&f=json',
};

describe('contract with apps/imports', () => {
  it('serves exactly the Catastro layers the imports read', () => {
    const layers = ['layers.py', 'ciclorrutas.py'].flatMap((file) =>
      [...readFileSync(new URL(file, IMPORTS), 'utf8').matchAll(/f"\{CATASTRO\}\/([^"]+)"/g)].map(
        (match) => `/catastro/${match[1]}/query`,
      ),
    );
    const served = [...ROUTES.keys()].filter((path) => path.startsWith('/catastro/'));
    expect(layers.length).toBeGreaterThan(0);
    expect(served.sort()).toEqual(layers.sort());
    expect(Object.keys(FIRST_PAGES).sort()).toEqual(served);
  });

  it.each(
    Object.entries(FIRST_PAGES),
  )('asks Catastro for %s with the query the import sent', async (path, query) => {
    const urls = [];
    const handler = createHandler({
      fetch: async (url) => {
        urls.push(url);
        return new Response('{"features":[]}');
      },
      env: { RELAY_TOKEN: TOKEN },
    });
    const res = await handler({
      rawPath: path,
      rawQueryString: query,
      headers: { 'x-relay-token': TOKEN, 'accept-encoding': 'gzip, deflate' },
      requestContext: { http: { method: 'GET' } },
    });
    expect(res.statusCode).toBe(200);
    expect(urls).toEqual([`${CATASTRO}${path.slice('/catastro'.length)}?${query}`]);
  });
});
