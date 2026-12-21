import {
  ANONIMOS_POR_MINUTO_PREDETERMINADO,
  CUOTA_DIARIA_PREDETERMINADA,
  FALLOS_DE_LLAVE_POR_MINUTO_PREDETERMINADO,
  LLAMADAS_EN_VIVO_POR_MINUTO_PREDETERMINADO,
  PARADEROS_EN_VIVO_POR_MINUTO_PREDETERMINADO,
  POR_MINUTO_PREDETERMINADO,
  RUTAS_POR_MINUTO_PREDETERMINADO,
} from './limites.js';

const ESCAPES: Record<string, string> = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
};

const escapar = (texto: string) => texto.replace(/[&<>"']/g, (c) => ESCAPES[c] ?? c);

const miles = (n: number) => n.toLocaleString('es-CO');

const ESTILO = `
  :root { color-scheme: light; }
  body { margin: 0; font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
    font-size: 1.125rem; line-height: 1.6; color: #1a1a1a; background: #ffffff; }
  main { max-width: 46rem; margin: 0 auto; padding: 1.5rem 1rem 3rem; }
  h1 { font-size: 2rem; line-height: 1.25; }
  h2 { font-size: 1.5rem; margin-top: 2.5rem; }
  a { color: #0b4f9c; text-decoration: underline; text-underline-offset: 0.15em; }
  a:focus-visible { outline: 3px solid #0b4f9c; outline-offset: 3px; }
  pre, code { font-family: ui-monospace, Menlo, Consolas, monospace; font-size: 1rem; }
  pre { background: #f2f2f2; color: #1a1a1a; padding: 1rem; overflow-x: auto; border-radius: 0.5rem; }
  table { border-collapse: collapse; width: 100%; }
  th, td { text-align: left; padding: 0.5rem; border-bottom: 1px solid #8a8a8a; vertical-align: top; }
  .saltar { position: absolute; left: -999rem; }
  .saltar:focus { left: 1rem; top: 1rem; background: #ffffff; padding: 0.5rem; }
`;

function comoPedir(contacto: string | undefined): string {
  if (!contacto) {
    return `<p>Todavía no hay un correo para pedir llaves. Vuelve pronto a esta página.</p>`;
  }
  const correo = escapar(contacto);
  const asunto = encodeURIComponent('Llave para la API de Mirador');
  return `<p>Escríbenos a <a href="mailto:${correo}?subject=${asunto}">${correo}</a> con:</p>
    <ul>
      <li>el nombre del proyecto,</li>
      <li>un correo de contacto,</li>
      <li>para qué vas a usar los datos.</li>
    </ul>
    <p>Te enviamos la llave por respuesta. Solo la verás esa vez: guárdala en un lugar seguro.</p>`;
}

/** The developer portal: what the API offers, how to use a key, the limits, the terms and how to ask for a key. */
export function paginaDesarrolladores(contacto: string | undefined): string {
  return `<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>API de Mirador para desarrolladores</title>
<style>${ESTILO}</style>
</head>
<body>
<a class="saltar" href="#contenido">Saltar al contenido</a>
<main id="contenido">
<h1>API de Mirador para desarrolladores</h1>
<p>Mirador reúne datos públicos de Colombia: empresas, medicamentos, obras, gasto de los municipios, precios y paraderos. Periodistas, investigadores y proyectos cívicos pueden usar los mismos datos desde su código.</p>

<h2>Qué puedes consultar</h2>
<table>
<thead><tr><th scope="col">Ruta</th><th scope="col">Qué responde</th></tr></thead>
<tbody>
<tr><td><code>GET /v1/fuentes</code></td><td>Cada fuente, su licencia y su última importación</td></tr>
<tr><td><code>GET /v1/empresas?q=</code></td><td>Empresas por nombre o NIT</td></tr>
<tr><td><code>GET /v1/empresas/{nit}</code></td><td>La ficha de una empresa</td></tr>
<tr><td><code>GET /v1/medicamentos/catalogo</code></td><td>El catálogo de medicamentos del INVIMA</td></tr>
<tr><td><code>GET /v1/obras?ciudad=</code></td><td>Obras públicas del SECOP II de un municipio</td></tr>
<tr><td><code>GET /v1/plata?ciudad=</code></td><td>Lo que firmaron las entidades de un municipio este año</td></tr>
<tr><td><code>GET /v1/precios</code></td><td>El último boletín de precios de Corabastos</td></tr>
<tr><td><code>GET /v1/precios/sipsa/mercados</code></td><td>Las plazas mayoristas del SIPSA del DANE y su último día con precios</td></tr>
<tr><td><code>GET /v1/precios/sipsa?municipio=</code></td><td>Los últimos precios por kilo del SIPSA en las plazas de un municipio (código DIVIPOLA)</td></tr>
<tr><td><code>GET /v1/paraderos</code></td><td>Estaciones y paraderos de TransMilenio</td></tr>
</tbody>
</table>

<h2>Cómo usar tu llave</h2>
<p>Envía la llave en el encabezado <code>Authorization</code> de cada petición. Nunca la pongas en la dirección (URL): esas peticiones se rechazan.</p>
<pre tabindex="0" aria-label="Ejemplo de petición con llave"><code>curl -H "Authorization: Bearer mir_live_TU_LLAVE" https://api-mirador.cerkya.com/v1/precios</code></pre>

<h2>Límites</h2>
<p>Cada llave puede hacer hasta ${miles(POR_MINUTO_PREDETERMINADO)} peticiones por minuto y ${miles(CUOTA_DIARIA_PREDETERMINADA)} por día. El día se cuenta en hora UTC, así que vuelve a empezar a las 7 de la noche de Colombia. Sin llave puedes hacer hasta ${ANONIMOS_POR_MINUTO_PREDETERMINADO} peticiones por minuto desde la misma dirección (en IPv6, desde la misma red /64), y el sistema olvida ese conteo al terminar el minuto. Las llegadas, novedades y buses de un paradero (<code>/v1/paraderos/:id/llegadas</code>, <code>/novedades</code> y <code>/buses</code>) se cuentan aparte: sin llave puedes consultar hasta ${PARADEROS_EN_VIVO_POR_MINUTO_PREDETERMINADO} paraderos distintos por minuto desde la misma dirección, con hasta ${miles(LLAMADAS_EN_VIVO_POR_MINUTO_PREDETERMINADO)} peticiones por minuto entre las tres. Sin llave, <code>/v1/rutas</code> acepta hasta ${RUTAS_POR_MINUTO_PREDETERMINADO} planes de viaje por minuto desde la misma dirección. Si tu proyecto necesita más, escríbenos.</p>

<h2>Errores</h2>
<table>
<thead><tr><th scope="col">Código</th><th scope="col">Respuesta</th><th scope="col">Qué hacer</th></tr></thead>
<tbody>
<tr><td>401</td><td><code>{"error":"api_key_invalida"}</code></td><td>La llave no existe, está mal escrita, fue revocada o llegó en la URL. Revisa el encabezado. Después de ${FALLOS_DE_LLAVE_POR_MINUTO_PREDETERMINADO} llaves inexistentes o revocadas en un minuto desde la misma dirección, la respuesta es 429 hasta que termine el minuto.</td></tr>
<tr><td>429</td><td><code>{"error":"limite_excedido"}</code></td><td>Pasaste el límite. Espera los segundos que indica el encabezado <code>Retry-After</code>.</td></tr>
<tr><td>503</td><td><code>{"error":"…_unavailable"}</code></td><td>El servicio no está disponible por ahora. Intenta más tarde.</td></tr>
</tbody>
</table>

<h2>Términos de uso</h2>
<ul>
<li>Los datos vienen de fuentes públicas. Cita la fuente que muestra <code>/v1/fuentes</code> y su licencia.</li>
<li>No uses los datos para identificar, perfilar o molestar a personas.</li>
<li>La llave es solo para tu proyecto. No la compartas ni la publiques en tu código.</li>
<li>Los datos se entregan como están, sin garantía. Pueden tener errores de la fuente.</li>
<li>Podemos revocar una llave que se use para abusar del servicio o que se haya publicado.</li>
</ul>

<h2>Qué guardamos de ti</h2>
<p>Solo el nombre del proyecto y un correo de contacto, para avisarte de cambios o de problemas con tu llave. De tus peticiones guardamos solo cuántas hiciste por día a cada ruta. No guardamos tu dirección IP, lo que buscas ni el contenido de las respuestas. De la llave guardamos solo una huella (hash) que no se puede revertir: ni nosotros podemos leerla.</p>

<h2>Cómo pedir una llave</h2>
${comoPedir(contacto)}
</main>
</body>
</html>
`;
}
