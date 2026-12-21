import { CATALOG } from '../sources/catalog.js';

export type AlcanceWifi = 'ciudad' | 'departamento';

/** Every source loaded into `zonas_wifi`, and whether it covers a city or a whole department. */
export const FUENTES_WIFI: Readonly<Record<string, AlcanceWifi>> = {
  'bogota-zonas-wifi': 'ciudad',
  'pereira-zonas-wifi': 'ciudad',
  'bucaramanga-zonas-wifi': 'ciudad',
  'cali-zonas-wifi': 'ciudad',
  'zipaquira-zonas-wifi': 'ciudad',
  'acacias-zonas-wifi': 'ciudad',
  'itagui-zonas-wifi': 'ciudad',
  'ibague-zonas-wifi': 'ciudad',
  'puerto-gaitan-zonas-wifi': 'ciudad',
  'valle-del-cauca-zonas-wifi': 'departamento',
  'risaralda-zonas-wifi': 'departamento',
  'casanare-zonas-wifi': 'departamento',
};

/** The publisher each wifi source credits, taken from the catalog. */
export const PUBLICADORES_WIFI: ReadonlyMap<string, string> = new Map(
  Object.keys(FUENTES_WIFI).map((id) => {
    const fuente = CATALOG.find((s) => s.id === id);
    if (!fuente) throw new Error(`${id} missing from the catalog`);
    return [id, fuente.entidad];
  }),
);
