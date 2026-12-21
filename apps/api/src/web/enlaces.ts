import type { WebConfig } from './config.js';

const PAQUETE = 'com.cerkya.mirador';

export const rutaObra = (id: string) => `/ver/obra/${id}`;
export const rutaEmpresa = (nit: string) => `/ver/empresa/${nit}`;
export const rutaPrecios = (fecha: string) => `/ver/precios/${fecha}`;
export const rutaPlata = (ciudad: string, anio: number) =>
  `/ver/plata/${encodeURIComponent(ciudad)}/${anio}`;

/** The custom-scheme link that opens Mirador on [ruta] where intents do not exist. */
export const esquemaMirador = (ruta: string) => `mirador://abrir${ruta}`;

/** An Android intent that opens Mirador on [ruta], or the store or install hint without it. */
export function abrirEnLaApp(ruta: string, web: WebConfig): string {
  const respaldo = web.tiendaUrl ?? `${web.baseUrl}${ruta}#instalar`;
  return `intent://abrir${ruta}#Intent;scheme=mirador;package=${PAQUETE};S.browser_fallback_url=${encodeURIComponent(respaldo)};end`;
}

export function assetLinks(web: WebConfig) {
  if (web.androidSha256.length === 0) return [];
  return [
    {
      relation: ['delegate_permission/common.handle_all_urls'],
      target: {
        namespace: 'android_app',
        package_name: PAQUETE,
        sha256_cert_fingerprints: web.androidSha256,
      },
    },
  ];
}
