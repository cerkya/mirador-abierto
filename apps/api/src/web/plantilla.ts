import { html } from 'hono/html';
import type { HtmlEscapedString } from 'hono/utils/html';
import type { WebConfig } from './config.js';
import { abrirEnLaApp, esquemaMirador } from './enlaces.js';

export type Html = HtmlEscapedString | Promise<HtmlEscapedString>;

export type Pagina = {
  titulo: string;
  descripcion: string;
  ruta: string | null;
  cuerpo: Html;
};

function recortar(texto: string, largo: number): string {
  return texto.length <= largo ? texto : `${texto.slice(0, largo - 1).trimEnd()}…`;
}

function instalar(web: WebConfig): Html {
  const tienda = web.tiendaUrl
    ? html`<p><a href="${web.tiendaUrl}">Descargar Mirador en Google Play</a></p>`
    : html`<p>Mirador todavía no está en las tiendas. Pronto podrás descargarla en Google Play.</p>`;
  return html`<section id="instalar" class="tarjeta">
      <h2>¿No tienes Mirador?</h2>
      ${tienda}
      <p class="nota">También puedes guardar esta página en tu pantalla de inicio desde el menú del navegador.</p>
    </section>`;
}

export function documento(pagina: Pagina, web: WebConfig): Html {
  const descripcion = recortar(pagina.descripcion, 200);
  const enlace = pagina.ruta
    ? html`<meta property="og:url" content="${web.baseUrl}${pagina.ruta}">
    <link rel="canonical" href="${web.baseUrl}${pagina.ruta}">`
    : '';
  const abrir = pagina.ruta
    ? html`<a class="boton" href="${abrirEnLaApp(pagina.ruta, web)}" data-app="${esquemaMirador(pagina.ruta)}">Abrir en la app</a>
      ${instalar(web)}`
    : html`<p><a href="/ver/">Ir al inicio de Mirador</a></p>`;
  return html`<!doctype html>
<html lang="es">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>${pagina.titulo} · Mirador</title>
    <meta name="description" content="${descripcion}">
    <meta name="theme-color" content="#081B3A">
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="Mirador">
    <meta property="og:locale" content="es_CO">
    <meta property="og:title" content="${pagina.titulo}">
    <meta property="og:description" content="${descripcion}">
    <meta property="og:image" content="${web.baseUrl}/ver/icono-512.png">
    ${enlace}
    <link rel="manifest" href="/ver/manifest.webmanifest">
    <link rel="icon" href="/ver/icono-192.png" type="image/png">
    <link rel="apple-touch-icon" href="/ver/icono-192.png">
    <link rel="stylesheet" href="/ver/estilos.css">
    <script src="/ver/app.js" defer></script>
  </head>
  <body>
    <header>Mirador</header>
    <main>
      ${pagina.cuerpo}
      ${abrir}
    </main>
    <footer class="nota">
      <p>Mirador por Cerkya. Datos públicos de Colombia, sin registro y gratis.</p>
      <p><a href="/privacidad">Política de privacidad</a></p>
    </footer>
  </body>
</html>`;
}
