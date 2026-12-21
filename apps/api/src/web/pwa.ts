import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

export const SHELL = [
  '/ver/',
  '/ver/estilos.css',
  '/ver/app.js',
  '/ver/icono-192.png',
  '/ver/icono-512.png',
];

const CACHE = `mirador-ver-${SHELL.filter((ruta) => ruta !== '/ver/')
  .reduce(
    (hash, ruta) => hash.update(new Uint8Array(estatico(ruta.slice('/ver/'.length)))),
    createHash('sha256'),
  )
  .digest('hex')
  .slice(0, 12)}`;

export const MANIFEST = {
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
};

export const SERVICE_WORKER = `const CACHE = '${CACHE}';
const SHELL = ${JSON.stringify(SHELL)};

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(SHELL)));
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== 'GET' || url.origin !== self.location.origin) return;
  if (event.request.mode === 'navigate') {
    event.respondWith(fetch(event.request).catch(() => caches.match('/ver/')));
    return;
  }
  if (SHELL.includes(url.pathname)) {
    event.respondWith(caches.match(url.pathname).then((hit) => hit || fetch(event.request)));
  }
});
`;

function estatico(nombre: string): Buffer {
  return readFileSync(new URL(`./estaticos/${nombre}`, import.meta.url));
}

export const ESTATICOS: Record<string, { tipo: string; cuerpo: Buffer }> = {
  'estilos.css': { tipo: 'text/css; charset=utf-8', cuerpo: estatico('estilos.css') },
  'app.js': { tipo: 'text/javascript; charset=utf-8', cuerpo: estatico('app.js') },
  'icono-192.png': { tipo: 'image/png', cuerpo: estatico('icono-192.png') },
  'icono-512.png': { tipo: 'image/png', cuerpo: estatico('icono-512.png') },
};
