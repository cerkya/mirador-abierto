import { html } from 'hono/html';
import type { Html, Pagina } from './plantilla.js';
import { ACTUALIZACION, type Bloque, SECCIONES, TITULO } from './privacidad-texto.js';

const CORREO = /([a-z]+@cerkya\.com)/;

function conCorreos(texto: string): Html {
  const partes = texto
    .split(CORREO)
    .map((parte, i) =>
      i % 2 === 1 ? html`<a href="mailto:${parte}">${parte}</a>` : html`${parte}`,
    );
  return html`${partes}`;
}

function bloque(contenido: Bloque): Html {
  if (typeof contenido === 'string') return html`<p>${conCorreos(contenido)}</p>`;
  return html`<ul class="lista">${contenido.map((item) => html`<li>${conCorreos(item)}</li>`)}</ul>`;
}

export function paginaPrivacidad(): Pagina {
  return {
    titulo: TITULO,
    descripcion:
      'Qué datos usa Mirador, cuáles se quedan en tu teléfono, cuáles salen y cómo ejercer tus derechos.',
    ruta: null,
    cuerpo: html`<h1>${TITULO}</h1>
      <p class="nota">${ACTUALIZACION}</p>
      ${SECCIONES.map(
        (seccion) => html`<section>
          <h2>${seccion.titulo}</h2>
          ${seccion.bloques.map(bloque)}
        </section>`,
      )}`,
  };
}
