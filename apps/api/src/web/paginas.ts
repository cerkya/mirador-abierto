import { html } from 'hono/html';
import type { EstadoFuente, Resultado, Veredicto } from '../empresas/veredicto.js';
import type { Obra } from '../obras/types.js';
import type { Plata } from '../plata/types.js';
import type { Boletin, Precio, Variacion } from '../precios/types.js';
import { rutaEmpresa, rutaObra, rutaPlata, rutaPrecios } from './enlaces.js';
import { fechaLarga, numero, pesos } from './formato.js';
import type { Pagina } from './plantilla.js';

const VEREDICTOS: Record<Veredicto, { titulo: string; texto: string; tono: string }> = {
  sfc: {
    titulo: 'Es una entidad vigilada por la Superfinanciera',
    texto: 'Existe, está al día y la Superfinanciera la vigila.',
    tono: 'ok',
  },
  sol: {
    titulo: 'Es una entidad vigilada por la Supersolidaria',
    texto: 'Existe y la Supersolidaria la vigila. Puede recibir ahorros de sus asociados.',
    tono: 'ok',
  },
  noacc: {
    titulo: 'Existe y está al día, pero no puede recibir tu plata',
    texto:
      'Está en la Cámara de Comercio, pero no la vigila la Superfinanciera. Si te pide plata por adelantado para darte un crédito, es una señal de estafa.',
    tono: 'ojo',
  },
  norenov: {
    titulo: 'Existe, pero no renovó su registro',
    texto:
      'Su matrícula no está al día: no la renueva hace más de un año. Pregunta por qué antes de pagarle.',
    tono: 'ojo',
  },
  cancelada: {
    titulo: 'Su registro está cancelado',
    texto:
      'Estuvo en la Cámara de Comercio, pero su matrícula está cancelada. No le des plata hasta saber por qué.',
    tono: 'mal',
  },
  none: {
    titulo: 'No la encontramos en ningún registro',
    texto:
      'Eso no prueba que sea una estafa, pero no podemos confirmar que exista. No le des plata ni datos hasta saber quién es.',
    tono: 'mal',
  },
};

const ESTADOS: Record<EstadoFuente, string> = {
  ok: 'Todo bien',
  alerta: 'Ojo',
  no_aparece: 'No aparece',
  pendiente: 'Pendiente',
};

const VARIACIONES: Record<Variacion, string> = {
  sube: 'Subió',
  baja: 'Bajó',
  estable: 'Sin cambio',
};

function fila(titulo: string, valor: string | null) {
  return valor === null ? '' : html`<dt>${titulo}</dt><dd>${valor}</dd>`;
}

function enlaceSecop(url: string | null) {
  return url ? html`<p><a href="${url}" rel="noopener">Ver el contrato en el SECOP</a></p>` : '';
}

function lugar(obra: Obra): string | null {
  const partes = [obra.ciudad, obra.departamento].filter((p) => p !== null);
  return partes.length ? partes.join(', ') : null;
}

export function paginaObra(obra: Obra): Pagina {
  const pagado = obra.pagado ? pesos(obra.pagado) : 'El SECOP todavía no muestra pagos';
  return {
    titulo: obra.ciudad ? `Obra pública en ${obra.ciudad}` : 'Obra pública',
    descripcion: obra.objeto,
    ruta: rutaObra(obra.id),
    cuerpo: html`<p class="nota">Obra pública</p>
      <h1>${obra.objeto}</h1>
      <dl>
        ${fila('Entidad que contrata', obra.entidad)}
        ${fila('Lugar', lugar(obra))}
        ${fila('Estado', obra.estado)}
        ${fila('Valor del contrato', obra.valor === null ? null : pesos(obra.valor))}
        ${fila('Pagado hasta ahora', pagado)}
        ${fila('Empieza', obra.inicio && fechaLarga(obra.inicio))}
        ${fila('Termina', obra.fin && fechaLarga(obra.fin))}
        ${fila('Contratista', obra.contratista)}
      </dl>
      ${enlaceSecop(obra.url)}
      <p class="nota">Datos públicos del SECOP II. El lugar es el municipio de la entidad que contrata.</p>`,
  };
}

export function paginaEmpresa(nit: string, resultado: Resultado): Pagina {
  const veredicto = VEREDICTOS[resultado.veredicto];
  const empresa = resultado.empresa;
  const nombre = empresa?.nombre ?? `NIT ${nit}`;
  const nitCompleto = empresa?.dv ? `${nit}-${empresa.dv}` : nit;
  return {
    titulo: `¿Es legal ${nombre}?`,
    descripcion: `${veredicto.titulo}. ${veredicto.texto}`,
    ruta: rutaEmpresa(nit),
    cuerpo: html`<p class="nota">Revisión de empresa</p>
      <h1>${nombre}</h1>
      <p>NIT ${nitCompleto}${empresa?.ciudad ? ` · ${empresa.ciudad}` : ''}</p>
      <section class="tarjeta">
        <h2 class="${veredicto.tono}">${veredicto.titulo}</h2>
        <p>${veredicto.texto}</p>
      </section>
      <h2>Lo que dicen los registros</h2>
      <ul class="lista">
        ${resultado.fuentes.map(
          (f) => html`<li>
            <strong>${f.nombre}</strong><br>
            <span class="${f.estado === 'ok' ? 'ok' : f.estado === 'alerta' ? 'ojo' : ''}">${ESTADOS[f.estado]}</span>: ${f.detalle}
          </li>`,
        )}
      </ul>
      <p class="nota">Datos públicos del RUES, la Superfinanciera, la Supersolidaria, Fogafín, la SIC y el SECOP.</p>`,
  };
}

function rango(menor: number | null, mayor: number | null): string | null {
  if (menor === null && mayor === null) return null;
  if (menor === null || mayor === null || menor === mayor) return pesos((menor ?? mayor) as number);
  return `${pesos(menor)} a ${pesos(mayor)}`;
}

function precio(p: Precio): string {
  const libra = rango(p.libraPrimera, p.libraExtra);
  if (libra) return `${libra} la libra`;
  const unidad = `${p.cantidad === 1 ? '' : `${numero(p.cantidad)} `}${p.presentacion.toLowerCase()}`;
  return `${rango(p.precioPrimera, p.precioExtra) ?? 'Sin precio'} por ${unidad}`;
}

export function paginaPrecios(boletin: Boletin): Pagina {
  const dia = fechaLarga(boletin.fecha);
  return {
    titulo: `Precios de Corabastos del ${dia}`,
    descripcion: `Precios mayoristas de ${numero(boletin.items.length)} productos en Corabastos, Bogotá.`,
    ruta: rutaPrecios(boletin.fecha),
    cuerpo: html`<p class="nota">Precios de la plaza</p>
      <h1>Precios de Corabastos del ${dia}</h1>
      <ul class="lista">
        ${boletin.items.map(
          (p) => html`<li>
            <strong>${p.producto}</strong><br>
            ${precio(p)}<br>
            <span class="nota">${p.variacion ? VARIACIONES[p.variacion] : 'Sin cambio'}</span>
          </li>`,
        )}
      </ul>
      <p class="nota">Boletín diario de Corabastos. Son precios al por mayor; en la tienda pueden ser más altos.</p>`,
  };
}

export function paginaPlata(plata: Plata): Pagina {
  const titulo = `La plata de ${plata.ciudad} en ${plata.anio}`;
  return {
    titulo,
    descripcion: `${pesos(plata.total)} en ${numero(plata.contratos)} contratos firmados por las entidades de ${plata.ciudad}.`,
    ruta: rutaPlata(plata.ciudad, plata.anio),
    cuerpo: html`<p class="nota">Plata del municipio</p>
      <h1>${titulo}</h1>
      <section class="tarjeta">
        <p><strong>${pesos(plata.total)}</strong></p>
        <p>en ${numero(plata.contratos)} contratos firmados por las entidades territoriales de ${plata.ciudad}${plata.departamento ? `, ${plata.departamento}` : ''}.</p>
      </section>
      <h2>En qué se gasta</h2>
      <ul class="lista">
        ${plata.porTipo.map(
          (g) =>
            html`<li><strong>${g.tipo}</strong><br>${pesos(g.total)} en ${numero(g.contratos)} contratos</li>`,
        )}
      </ul>
      <h2>Quién contrata</h2>
      <ul class="lista">
        ${plata.porEntidad.map(
          (g) =>
            html`<li><strong>${g.entidad ?? 'Entidad sin nombre'}</strong><br>${pesos(g.total)} en ${numero(g.contratos)} contratos</li>`,
        )}
      </ul>
      <h2>Los contratos más grandes</h2>
      <ul class="lista">
        ${plata.mayores.map(
          (m) => html`<li>
            <strong>${m.objeto}</strong><br>
            ${pesos(m.valor)}${m.entidad ? ` · ${m.entidad}` : ''}<br>
            ${m.contratista ? html`<span class="nota">Contratista: ${m.contratista}</span>` : ''}
            ${enlaceSecop(m.url)}
          </li>`,
        )}
      </ul>
      <p class="nota">Datos públicos del SECOP II. Solo cuenta lo que firmaron las alcaldías, gobernaciones y otras entidades territoriales.</p>`,
  };
}

export function paginaInicio(): Pagina {
  return {
    titulo: 'Mirador',
    descripcion: 'Datos públicos de Colombia, fáciles de leer.',
    ruta: '/ver/',
    cuerpo: html`<h1>Mirador</h1>
      <p>Datos públicos de Colombia, fáciles de leer: obras, empresas, precios de la plaza y la plata de tu municipio.</p>
      <p>Cuando alguien te comparte algo de Mirador, lo ves aquí, sin registro.</p>`,
  };
}

export function paginaError(
  titulo: string,
  texto: string,
  extra: Pagina['cuerpo'] | '' = '',
): Pagina {
  return {
    titulo,
    descripcion: texto,
    ruta: null,
    cuerpo: html`<h1>${titulo}</h1>
      <p>${texto}</p>
      ${extra}`,
  };
}
